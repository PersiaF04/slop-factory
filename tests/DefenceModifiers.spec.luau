-- Critter Defence (#1756): endless-mode wave modifiers — determinism, cadence,
-- tuned-wave exclusion, cap respect, and DefenceSync exposure.
local Defence = require("../templates/simulator/src/shared/Defence")
local DefenceRun = require("../templates/simulator/src/server/DefenceRun")

local function totalBodies(list: { { any } }): number
	local sum = 0
	for _, entry in list do
		sum += entry[2]
	end
	return sum
end

return function(t)
	t.test("tuned waves never receive a modifier regardless of roll", function()
		for wave = 1, #Defence.WAVES do
			for _, roll in { 0, 0.5, 1 } do
				local _, mod = Defence.spawnList(wave, roll)
				t.expect(Defence.modifier(wave, roll) == nil and mod == nil, `wave {wave}`)
			end
		end
	end)

	t.test("endless modifiers land on cadence and are deterministic by roll", function()
		local base = #Defence.WAVES
		for offset = 1, 12 do
			local want = offset % Defence.MODIFIER_EVERY == 0
			t.expect((Defence.modifier(base + offset, 0.1) ~= nil) == want, `wave {base + offset}`)
		end
		local w = base + Defence.MODIFIER_EVERY
		t.expect(Defence.modifier(w, 0.1) == Defence.modifier(w, 0.1), "same roll agrees")
		t.expect(Defence.modifier(w, nil) == nil, "nil roll yields nil")
		local seen, count = {}, 0
		for _, roll in { 0.0, 0.5, 0.9 } do
			local key = Defence.modifier(w, roll)
			t.expect(key ~= nil and Defence.MODIFIERS[key] ~= nil, `valid key for {roll}`)
			if not seen[key :: string] then
				seen[key :: string] = true
				count += 1
			end
		end
		t.expect(count == #Defence.MODIFIER_ORDER, "different rolls vary across all modifiers")
	end)

	t.test("armoured caps at ENDLESS_CAP, swift at MAX_SPEED, swarm at LIVE_BUDGET", function()
		t.expect(
			Defence.enemyHp(Defence.ENDLESS_CAP + 30, "scout", "armoured")
				== Defence.enemyHp(Defence.ENDLESS_CAP, "scout", "armoured"),
			"armoured HP stops growing past ENDLESS_CAP"
		)
		t.expect(Defence.enemyHp(33, "scout", "armoured") > Defence.enemyHp(33, "scout"))
		t.expect(Defence.enemyHp(33, "scout", "swarm") < Defence.enemyHp(33, "scout"))
		for typeId, spec in Defence.ENEMIES do
			local swift = Defence.enemySpeed(typeId, "swift")
			t.expect(swift <= Defence.MAX_SPEED, `{typeId} swift respects MAX_SPEED`)
			if spec.speed < Defence.MAX_SPEED then
				t.expect(swift > spec.speed, `{typeId} speeds up under swift`)
			end
		end
		local baseList = Defence.spawnList(33)
		local swarmList, swarmMod = Defence.spawnList(33, 0.9)
		t.expect(swarmMod == "swarm", "roll 0.9 picks swarm")
		t.expect(
			totalBodies(swarmList) > totalBodies(baseList)
				and totalBodies(swarmList) <= Defence.LIVE_BUDGET,
			"wave 33 swarm adds bodies within LIVE_BUDGET"
		)
		local lateSwarm, lateMod = Defence.spawnList(60, 0.9)
		t.expect(lateMod == "swarm" and totalBodies(lateSwarm) <= Defence.LIVE_BUDGET)
	end)

	t.test("DefenceRun applies the modifier and exposes it on DefenceSync state", function()
		local api, run = DefenceRun.new({
			roll = function()
				return 0.0
			end,
		})
		run.wave = #Defence.WAVES + Defence.MODIFIER_EVERY - 1
		api.startWave()
		t.expect(api.state().modifier == "armoured", "sync exposes modifier")
		local id = api.spawn("scout")
		t.expect(run.enemies[id].hp == Defence.enemyHp(run.wave, "scout", "armoured"))
		t.expect(run.enemies[id].armour == (Defence.MODIFIERS.armoured.armour or 0))
		api.startWave()
		t.expect(api.state().modifier == nil, "off-cadence wave clears modifier")
	end)
end
