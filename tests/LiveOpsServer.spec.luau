-- Framework LiveOps (#333) with a fake DataStore, clock and saves, and the real Economy.
local Economy = require("../packages/framework/src/Economy")
local LiveOps = require("../packages/framework/src/LiveOps")

local DAY = 86400

local function setup(entry: any, reset: boolean?, claimed: any?)
	local clock = { now = 100 * DAY + 3600 }
	local store = { entry = entry }
	function store.GetAsync(self: any, key: string)
		assert(key == LiveOps.ENTRY, `unexpected entry {key}`)
		if self.entry == "down" then
			error("DataStore unreachable")
		end
		return self.entry
	end
	local data = { currencies = { Coins = 0 }, daily = LiveOps.defaults().daily }
	local events: { any } = {}
	local multipliers: any = {}
	local live = LiveOps.new({
		config = {
			streak = {
				currency = "Coins",
				rewards = { 10, 20 },
				resetHour = 0,
				reset = reset,
				freezes = 1,
			},
			events = {},
		},
		saves = {
			get = function()
				return data
			end,
		},
		economy = Economy.new({ "Coins" }),
		multipliers = multipliers,
		store = store,
		analytics = {
			custom = function(_, name, value)
				table.insert(events, { name, value })
			end,
		},
		clock = function()
			return clock.now
		end,
		claimed = claimed,
	})
	return live, data, clock, store, multipliers, events
end

return function(t)
	t.test(
		"a paid claim tells the game its new streak day; a refused one doesn't (#888)",
		function()
			local heard = {}
			local live, _, clock = setup(nil, nil, function(player, data, streak)
				table.insert(heard, { player, data.daily.streak, streak })
			end)
			live.claim("p")
			live.claim("p")
			clock.now += DAY
			live.claim("p")
			t.expect(#heard == 2 and heard[1][1] == "p" and heard[1][3] == 1, "day 1 heard once")
			t.expect(heard[2][2] == 2 and heard[2][3] == 2, "then day 2")
		end
	)

	t.test("a double claim the same day pays once; the next day pays day 2", function()
		local live, data, clock, _, _, events = setup(nil)
		t.expect(live.claim("p") and data.currencies.Coins == 10)
		local ok, reason = live.claim("p")
		t.expect(not ok and reason == "already claimed today" and data.currencies.Coins == 10)
		clock.now += DAY
		t.expect(live.claim("p") and data.currencies.Coins == 30)
		t.expect(#events == 2 and events[2][1] == "DailyStreak" and events[2][2] == 2)
	end)

	t.test("a missed day pauses the streak unless the spec resets past its freezes", function()
		for _, reset in { false, true } do
			local live, data, clock = setup(nil, reset)
			live.claim("p")
			clock.now += 3 * DAY -- two missed days, one freeze
			t.expect(live.claim("p") and data.daily.streak == (if reset then 1 else 2), `{reset}`)
		end
	end)

	t.test(
		"the streak view says when a claim pays, its day and reward, and running events",
		function()
			local now = 100 * DAY + 3600
			local live, _, clock =
				setup({ events = { { id = "frost", startsAt = now - 10, endsAt = now + 10 } } })
			live.refresh()
			local view = live.view("p")
			t.expect(view.ready and view.day == 1 and view.reward == 10 and #view.rewards == 2)
			t.expect(
				#view.events == 1
					and view.events[1].id == "frost"
					and view.events[1].endsAt == now + 10
			)
			live.claim("p")
			view = live.view("p")
			t.expect(not view.ready and view.day == 1 and view.reward == 0)
			clock.now += DAY
			view = live.view("p")
			t.expect(view.ready and view.day == 2 and view.reward == 20 and #view.events == 0)
		end
	)

	t.test("the view counts down to the next streak day and says if a miss is safe", function()
		for _, reset in { false, true } do
			local live, _, clock = setup(nil, reset)
			live.claim("p")
			local view = live.view("p")
			t.expect(view.nextAt == 101 * DAY and view.nextAt > clock.now, `{view.nextAt}`)
			t.expect(view.freezes == (if reset then 1 else nil), `{reset}`)
		end
	end)

	t.test("running events boost the event source; a bad entry keeps the last good one", function()
		local now = 100 * DAY + 3600
		local good =
			{ events = { { id = "frost", startsAt = now - 10, endsAt = now + 10, boost = 1 } } }
		local live, _, clock, store, multipliers = setup(good)
		t.expect(live.refresh() and multipliers.event[1] == 1)
		store.entry = { events = { { id = "x", startsAt = 20, endsAt = 10 } } }
		local ok, reason = live.refresh()
		t.expect(not ok and string.find(reason or "", "rejected", 1, true), reason)
		t.expect(multipliers.event[1] == 1, "still boosted by the last good config")
		store.entry = "down"
		t.expect(not live.refresh() and multipliers.event[1] == 1)
		clock.now += 20
		live.refresh()
		t.expect(#multipliers.event == 0, "the event ended")
	end)

	t.test("without a streak (no currency) a claim pays nothing", function()
		local live = LiveOps.new({
			config = { events = {} },
			saves = {
				get = function()
					return {}
				end,
			},
			economy = Economy.new({}),
			multipliers = {},
			store = {
				GetAsync = function()
					return nil
				end,
			},
			clock = function()
				return 0
			end,
		})
		local ok, reason = live.claim("p")
		t.expect(not ok and reason == "no streak")
	end)
end
