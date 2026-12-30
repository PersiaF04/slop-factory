-- Critter Defence determinism (#1756): the same fixed inputs replayed give the same
-- wave outcomes. The run carries no RNG or wall clock — waves come from Defence.WAVES
-- and spawnList, routes alternate by spawn index, and DefenceForks.pick orders targets
-- by strict comparisons — so an identical placement script must march identically.
local Defence = require("../templates/simulator/src/shared/Defence")
local DefenceRun = require("../templates/simulator/src/server/DefenceRun")

local ana = { Name = "ana" }
local DT = 0.25 -- the spec's fixed frame step
local WAVES = 30 -- the whole tuned set

-- The fixed placement script: species, pad and level chosen once here, not generated.
local TOWERS = {
	{ species = "leaf_glider", pad = 1, level = 9 },
	{ species = "thunder_ray", pad = 5, level = 9 },
	{ species = "gale_moth", pad = 9, level = 9 },
	{ species = "puff_sprite", pad = 12, level = 9 },
}

-- Deep equality for outcome tables: values and nested tables, checked both directions.
local function same(a: any, b: any): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not same(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

-- One scripted replay: join, buy the script's towers, then early-call every wave until
-- the tuned set is beaten. The scripted Anchor never falls — lives refill before each
-- tick, since a single tick can drain more than twenty (wave 30's walkers) — so all
-- thirty waves march whatever the leaks. Each wave's leaked count carries what lives
-- would have shown.
local function replay(t: any, towers: { any }): any
	local killed, leaked, spawned = 0, 0, {}
	local api, run = DefenceRun.new({
		spawned = function(_, typeId)
			spawned[typeId] = (spawned[typeId] or 0) + 1
		end,
		killed = function()
			killed += 1
		end,
		leaked = function()
			leaked += 1
		end,
	})
	api.join(ana)
	run.breeze[ana] = 1e5 -- script resource: the same purse buys the same towers
	for _, plan in towers do
		t.expect(api.place(ana, plan.species, plan.pad, plan.level, 0), `placed {plan.species}`)
	end
	local waves = {}
	for _ = 1, 30000 do -- ~2 h of sim; thirty waves take a tenth of it
		run.lives = Defence.SHARED_LIVES
		api.tick(DT)
		if run.phase == "build" then
			if run.cleared > 0 then
				waves[run.cleared] = {
					t = run.t,
					lives = run.lives,
					killed = killed,
					leaked = leaked,
					breeze = run.breeze[ana],
				}
			end
			if run.cleared >= WAVES then
				break
			end
			t.expect(api.nextWave(ana), `early call after wave {run.cleared}`)
		end
	end
	return { waves = waves, spawned = spawned, cleared = run.cleared, lives = run.lives, t = run.t }
end

return function(t)
	t.test("the same script replays to identical outcomes over thirty waves", function()
		local first = replay(t, TOWERS)
		local second = replay(t, TOWERS)
		t.expect(first.cleared == WAVES and #first.waves == WAVES, "all thirty marched")
		t.expect(
			first.spawned.walker ~= nil and first.waves[WAVES].killed > 0,
			"the march fought: bosses spawned and drones fell"
		)
		t.expect(same(first, second), "identical inputs, identical march")
	end)

	-- There is no seed to vary — the sim has none — so the sanity check varies the
	-- inputs themselves: a weaker script must land a different march, proving the
	-- outcomes aren't tautologically equal.
	t.test("a weaker script lands a different march", function()
		local strong = replay(t, TOWERS)
		local weak = replay(t, { { species = "leaf_glider", pad = 1, level = 1 } })
		t.expect(not same(strong, weak), "the inputs feed the outcomes")
	end)

	-- The seam the determinism rests on: no RNG and no wall clock anywhere the run
	-- reads. Guards a future "small" math.random from quietly breaking replays.
	t.test("the sim reads no RNG and no wall clock", function()
		local fs = require("@lune/fs")
		local src = ""
		for _, path in
			{
				"templates/simulator/src/server/DefenceRun.luau",
				"templates/simulator/src/shared/Defence.luau",
				"templates/simulator/src/shared/DefenceForks.luau",
				"templates/simulator/src/shared/DefenceMaps.luau",
				"templates/simulator/src/shared/DefenceLayout.luau",
			}
		do
			src ..= fs.readFile(path)
		end
		for _, word in { "math.random", "os.clock", "os.time", "Random.new" } do
			t.expect(src:find(word, 1, true) == nil, `no {word} in the sim`)
		end
	end)
end
