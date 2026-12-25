--!strict
-- One playtest for Lune (tests/PlaytestGate.spec) and the engine test place (tests/engine): builds
-- a template's new-player bot from injected modules, plays it for 10 minutes with a fixed seed
-- and judges it against the #295 bar. Requires nothing, so both runtimes pass their own modules.
local Harness = {}

-- A template still below the bar, with its #295 lift part. The list only shrinks: a listed
-- template that now passes fails until it is removed.
Harness.PENDING = {} :: { [string]: string }
Harness.SECONDS = 600

-- `f`: framework modules (Collectibles, Economy, Inventory, Multipliers, Odds, Playtest);
-- `t`: the template's Config, Rules and Bot. Returns the playtest's raw metrics (Playtest.run).
function Harness.metrics(f: any, t: any): any
	local config = t.Config
	if t.Bot.deps then -- a bot that builds its own deps and tick (obby); the rest is the simulator's
		local bot = t.Bot.new(config, t.Bot.deps(f, t))
		return f.Playtest.run(bot, Harness.SECONDS, t.Bot.TICK)
	end
	local collection = f.Collectibles.new(config.collection)
	local seed = 295 -- an LCG, the same in both runtimes: the playtest is deterministic
	local bot = t.Bot.new(config, {
		rules = t.Rules,
		economy = f.Economy.new(config.currencies),
		inventory = f.Inventory.new({
			collection = collection,
			capacity = config.inventory.capacity,
			slots = config.inventory.slots,
		}),
		roll = function()
			return f.Odds.roll(collection, 1, function()
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end)
		end,
		total = f.Multipliers.total,
	})
	return f.Playtest.run(bot, Harness.SECONDS, config.train.cooldown)
end

-- The bar failures (Playtest.check) of that playtest.
function Harness.failures(f: any, t: any): { string }
	return f.Playtest.check(Harness.metrics(f, t))
end

-- Returns (meets the verdict, report line and the R01 measured line), honouring PENDING.
function Harness.play(template: string, f: any, t: any): (boolean, string)
	local metrics = Harness.metrics(f, t)
	local failures = f.Playtest.check(metrics)
	local verdict = if #failures == 0 then "pass" else table.concat(failures, "; ")
	local report = `playtest {template}: {verdict}`
	local r01 = `\n  {f.Playtest.r01(metrics)}`
	local pending = Harness.PENDING[template]
	if pending and #failures == 0 then
		return false, `{report}: remove {template} from PENDING{r01}`
	elseif pending then
		return true, `{report} (pending {pending}){r01}`
	end
	return #failures == 0, report .. r01
end

return Harness
