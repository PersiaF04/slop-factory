local fs = require("@lune/fs")
local Catalogue = require("../packages/framework/src/Catalogue")
local Config = require("../templates/tycoon/src/shared/Config")
local Cues = require("../packages/framework/src/Cues")
local Economy = require("../packages/framework/src/Economy")
local LiveEvents = require("../packages/framework/src/LiveEvents")
local LiveOps = require("../packages/framework/src/LiveOps")
local Multipliers = require("../packages/framework/src/Multipliers")
local Rebirth = require("../packages/framework/src/Rebirth")
local Rules = require("../templates/tycoon/src/shared/Rules")
local SessionHooks = require("../packages/framework/src/SessionHooks")
local Visits = require("../packages/framework/src/Visits")

return function(t)
	t.test("sample config passes the catalogue and starts with a free dropper", function()
		Catalogue.new(Config.monetization, Config.currencies)
		local data = Rules.defaults(Config)
		t.expect(data.currencies.Cash == 0 and data.pending == 0 and data.rebirths == 0)
		t.expect(Rules.available(Config, data, "dropper1") and Config.buttons[1].cost == 0)
	end)

	t.test("one plot per player, freed on leave", function()
		local plots = { false, false }
		t.expect(Rules.claim(plots, "a") == 1 and Rules.claim(plots, "b") == 2)
		t.expect(Rules.claim(plots, "a") == nil, "already has a plot")
		t.expect(Rules.claim(plots, "c") == nil, "server full")
		t.expect(Rules.release(plots, "a") == 1 and Rules.claim(plots, "c") == 1)
		t.expect(Rules.release(plots, "nobody") == nil)
	end)

	t.test("buttons build in order and charge once", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.currencies.Cash = 300
		t.expect(not Rules.buy(Config, economy, "p", data, "conveyor"), "needs dropper1 first")
		t.expect(Rules.buy(Config, economy, "p", data, "dropper1") and data.currencies.Cash == 300)
		t.expect(Rules.buy(Config, economy, "p", data, "conveyor") and data.currencies.Cash == 285)
		t.expect(not Rules.buy(Config, economy, "p", data, "conveyor"), "already built")
		t.expect(not Rules.buy(Config, economy, "p", data, "walls"), "needs dropper2")
		t.expect(Rules.buy(Config, economy, "p", data, "dropper2") and data.currencies.Cash == 185)
		data.built.dropper2 = nil
		data.currencies.Cash = 10
		t.expect(not Rules.buy(Config, economy, "p", data, "dropper2"), "can't afford")
		t.expect(data.currencies.Cash == 10 and not data.built.dropper2)
		t.expect(not Rules.buy(Config, economy, "p", data, "nothing"), "unknown button")
	end)

	t.test("droppers pay on their interval, scaled and floored", function()
		local data = Rules.defaults(Config)
		t.expect(Rules.drops(Config, data, 1, 1) == 0, "nothing built")
		data.built = { dropper1 = true, dropper2 = true, conveyor = true }
		t.expect(Rules.drops(Config, data, 1, 1) == 1 and Rules.drops(Config, data, 2, 1) == 6)
		t.expect(Rules.drops(Config, data, 2, 2.5) == 15 and Rules.drops(Config, data, 3, 1.5) == 1)
	end)

	t.test("collecting moves pending cash into the balance once", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		t.expect(Rules.collect(Config, economy, "p", data) == 0, "empty collector")
		data.pending = 42
		t.expect(Rules.collect(Config, economy, "p", data) == 42 and data.currencies.Cash == 42)
		t.expect(Rules.collect(Config, economy, "p", data) == 0 and data.currencies.Cash == 42)
	end)

	t.test("idle income pays a capped share of the base's rate", function()
		local data = Rules.defaults(Config)
		data.built = { dropper1 = true, dropper2 = true }
		t.expect(Rules.perSecond(Config, data) == 3.5)
		t.expect(Rules.offline(Config, data, 1000, 1) == 0 and data.lastSeen == 1000, "first visit")
		t.expect(Rules.offline(Config, data, 1100, 2) == 350 and data.pending == 350)
		t.expect(Rules.offline(Config, data, 1e6, 1) == 12600, "capped at two hours")
		t.expect(
			Rules.offline(Config, data, 5, 1) == 0 and data.pending == 12950,
			"clock went back"
		)
	end)

	t.test("passes: cash bonus stacks with rebirths, auto collect flag", function()
		local none, all = function()
			return false
		end, function()
			return true
		end
		t.expect(
			select(1, Rules.perks(Config, none)) == 0 and not select(2, Rules.perks(Config, none))
		)
		local bonus, autoCollect = Rules.perks(Config, all)
		t.expect(bonus == 1 and autoCollect)
		local data = Rules.defaults(Config)
		t.expect(Rules.multiplier(Config, data, 0) == 1)
		data.rebirths = 2
		local stack = Multipliers.total({ rebirth = { 1.1 ^ 2 - 1 }, pass = { 1 } })
		t.expect(Rules.multiplier(Config, data, bonus) == stack, "x1.1 x1.1 rebirths, x2 pass")
		t.expect(math.abs(stack - 2.42) < 1e-9)
	end)

	t.test("rebirth charges the formula and tears the base down", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.built, data.pending, data.currencies.Cash = { dropper1 = true }, 5, 8999
		t.expect(not Rebirth.perform(Config.rebirth, economy, "p", data), "too poor")
		data.currencies.Cash = 12000
		t.expect(Rebirth.perform(Config.rebirth, economy, "p", data) and data.currencies.Cash == 0)
		Rules.teardown(data)
		t.expect(data.rebirths == 1 and next(data.built) == nil and data.pending == 0)
		t.expect(Rebirth.cost(Config.rebirth, data.rebirths) == 9990)
	end)

	t.test("plots and button slots never overlap", function()
		local a, b = Rules.plotOrigin(1), Rules.plotOrigin(2)
		t.expect(a[1] == 0 and b[1] - a[1] > Rules.PLOT_SIZE, "a gap between plots")
		local half = Rules.PLOT_SIZE / 2
		for i = 1, #Config.buttons do
			local x, pad, build = Rules.slot(i)
			t.expect(math.abs(x) < half and math.abs(pad[3]) < half and pad[3] > build[3])
			t.expect(i == 1 or x > Rules.slot(i - 1), "one lane per button")
		end
	end)

	t.test("each second fills the collector; Auto Collect banks it", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.built = { dropper1 = true, dropper2 = true }
		Rules.tick(Config, economy, "p", data, 1, 1, false)
		Rules.tick(Config, economy, "p", data, 2, 2, false)
		t.expect(data.pending == 13 and data.currencies.Cash == 0, "1, then (1 + 5) x2")
		Rules.tick(Config, economy, "p", data, 3, 1, true)
		t.expect(data.pending == 0 and data.currencies.Cash == 14, "auto collected")
	end)

	-- A greedy player who banks every second: the seconds each purchase waits, through `rebirths`
	-- rebirths. The #295 bar: no wait over 2 minutes in the first session, none over 5 later.
	local function waits(rebirths: number): { number }
		local economy, data, out = Economy.new(Config.currencies), Rules.defaults(Config), {}
		local second, waited = 0, 0
		while data.rebirths <= rebirths do
			local goalCost = Rebirth.cost(Config.rebirth, data.rebirths)
			for _, button in Config.buttons do
				if Rules.available(Config, data, button.id) then
					goalCost = math.min(goalCost, button.cost)
				end
			end
			if economy:balance(data, "Cash") >= goalCost then
				local bought = false
				for _, button in Config.buttons do
					bought = bought or Rules.buy(Config, economy, "p", data, button.id)
				end
				if not bought and Rebirth.perform(Config.rebirth, economy, "p", data) then
					Rules.teardown(data)
				end
				table.insert(out, waited)
				waited = 0
			else
				second += 1
				waited += 1
				local scale = Rules.multiplier(Config, data, 0)
				Rules.tick(Config, economy, "p", data, second, scale, true)
			end
		end
		return out
	end

	t.test("the build curve has no dead zones and rebirth pays off in one session", function()
		local first, total = waits(0), 0
		for i, seconds in first do
			t.expect(seconds <= 120, `purchase {i} waited {seconds}s`)
			total += seconds
		end
		t.expect(#first == #Config.buttons + 1 and total < 20 * 60, `first rebirth at {total}s`)
		for i, seconds in waits(3) do
			t.expect(seconds <= 300, `purchase {i} waited {seconds}s after rebirths`)
		end
	end)

	t.test("goals: the cheapest button on show, then the rebirth, each with its wait", function()
		local data = Rules.defaults(Config)
		data.built = { dropper1 = true, conveyor = true }
		local goal, long = Rules.goals(Config, data, 9000, 10, 3)
		t.expect(goal == "Build Moss Press: 100 (30s)", goal)
		t.expect(long == "Rebirth 1: 9.0K (50m) for +10% Cash", long)
		for _, button in Config.buttons do
			data.built[button.id] = true
		end
		t.expect(Rules.goals(Config, data, 9000, 9000, 0) == "Rebirth 1: 9.0K (ready)")
		t.expect(Rules.eta(10, 0, 0) == "?" and Rules.eta(130, 10, 2) == "1m")
	end)

	t.test("return hooks: a LiveOps cash streak, paid once a day, and a weekend boost", function()
		local economy, data, day = Economy.new(Config.currencies), Rules.defaults(Config), 86400
		local now = 10 * day
		local live = LiveOps.new({
			config = Config.liveops,
			saves = {
				get = function()
					return data
				end,
			},
			economy = economy,
			multipliers = {},
			store = {},
			clock = function()
				return now
			end,
		})
		t.expect(live.view("p").ready and live.view("p").reward == 100, "day 1 claim ready")
		t.expect(live.claim("p") and data.currencies.Cash == 100)
		now += 60
		t.expect(not live.claim("p") and not live.view("p").ready, "once a day")
		now = 11 * day
		t.expect(live.claim("p") and data.currencies.Cash == 300)
		local streak, event = Rules.returns(Config, data, 0)
		t.expect(streak == "Streak day 2: 400 tomorrow" and event == "", streak)
		-- Unix day 2 was a Saturday: boosted Saturday and Sunday, not Friday or Monday.
		local saturday = (2 + 7 * 2900) * day
		for offset, boost in { [-1] = 0, [0] = 1, [1] = 1, [2] = 0 } do
			local at = saturday + offset * day + 3600
			t.expect(Rules.eventBoost(Config, LiveEvents, at) == boost, `day {offset}`)
		end
		t.expect(select(2, Rules.returns(Config, data, 1)) == "Weekend: x2 Cash")
		local boost, endsAt = Rules.eventBoost(Config, LiveEvents, saturday + 3600)
		t.expect(boost == 1 and endsAt == saturday + 2 * day, "ends Monday 00:00 UTC")
		t.expect(
			select(2, Rules.returns(Config, data, 1, "1d 4h")) == "Weekend: x2 Cash, ends in 1d 4h"
		)
		t.expect(select(2, Rules.eventBoost(Config, LiveEvents, saturday - 3600)) == nil)
		t.expect(Rules.multiplier(Config, data, 1, 1) == 4, "x2 pass, x2 weekend")
	end)

	t.test("social: friends on the server raise Cash, and the HUD says so", function()
		local data = Rules.defaults(Config)
		t.expect(Rules.multiplier(Config, data, 0, 0, 0.2) == 1.2, "two friends")
		t.expect(Rules.multiplier(Config, data, 1, 1, 0.4) == 5.6, "pass, weekend, four friends")
		t.expect(Rules.social(Config, 0) == "Play with friends: +10% each")
		t.expect(Rules.social(Config, 0.3) == "Friends here: +30% Cash")
		t.expect(Rules.social({ cash = "Cash" }, 0) == "", "no friend bonus in the spec")
	end)

	t.test("rebirth board: top rows, then your own row and the gap to the next rank", function()
		local top = {
			{ userId = 1, name = "Ana", score = 12, rank = 1 },
			{ userId = 2, name = "Bo", score = 5, rank = 2 },
		}
		local rows = Rules.boardRows(top, 3, 3)
		t.expect(#rows == 3 and rows[1] == "#1 Ana 12" and rows[3] == "You 3  +3 to #2", rows[3])
		t.expect(#Rules.boardRows(top, 2, 5) == 2, "already listed")
		t.expect(Rules.boardRows({}, 3, 0)[1] == "You 0", "empty board")
	end)

	t.test("game feel: an unaffordable pad jams at most once every few seconds", function()
		t.expect(Rules.jams(nil, 10) and not Rules.jams(10, 12) and Rules.jams(10, 13))
	end)

	t.test("while you were away: idle cash in the collector, after a real break", function()
		t.expect(
			Rules.away(Config, 1250, 3600) == "While you were away: +1.2K Cash in your collector"
		)
		t.expect(Rules.away(Config, 5, 30) == nil and Rules.away(Config, 0, 3600) == nil)
	end)

	t.test("goal rail progress: the next goal's id and share, then the rebirth's", function()
		local data = Rules.defaults(Config)
		data.built = { dropper1 = true, conveyor = true }
		local id, progress, long = Rules.progress(Config, data, 9000, 90)
		t.expect(id == "dropper2" and progress == 0.9 and long == 0.01)
		for _, button in Config.buttons do
			data.built[button.id] = true
		end
		id, progress = Rules.progress(Config, data, 9000, 18000)
		t.expect(id == "rebirth1" and progress == 1, "capped at full")
	end)

	t.test("cues: rebirth pulse, a full collector's dot, and the idle nudge", function()
		local state = Cues.new()
		local view =
			{ cash = 50, pending = 60, rebirthCost = 9000, goalId = "dropper2", goalProgress = 1 }
		local shown = Rules.cues(Cues, state, view)
		t.expect(#shown == 1 and shown[1].on == "collector" and shown[1].kind == "dot")
		view.pending = 0
		t.expect(#Rules.cues(Cues, state, view) == 0, "collecting clears it")
		view.cash = 9000
		Cues.step(state, 20, false)
		shown = Rules.cues(Cues, state, view)
		t.expect(#shown == 2 and shown[1].on == "rebirth" and shown[2].kind == "nudge")
		Cues.step(state, 0.5, true)
		t.expect(#Rules.cues(Cues, state, view) == 1, "acting clears the nudge")
	end)

	t.test("HUD numbers abbreviate for small screens", function()
		t.expect(Rules.abbreviate(999) == "999" and Rules.abbreviate(1250) == "1.2K")
		t.expect(Rules.abbreviate(3_460_000) == "3.4M" and Rules.abbreviate(7.8e12) == "7.8T")
	end)

	t.test("only the plot's owner can use its pads, so a visitor just looks", function()
		local owner, visitor = {}, {}
		t.expect(Rules.ownerTouch(owner, owner) and not Rules.ownerTouch(visitor, owner))
		t.expect(not Rules.ownerTouch(nil, nil), "no character yet: nothing happens")
	end)

	t.test("visits follow the host's setting, then the spec, then friends", function()
		local saves = { host = {} }
		local visits = Visits.new({
			settingOf = function(host)
				return Rules.visitSetting(Config, saves[host]) :: any
			end,
			isFriends = function(a, b)
				return a == "friend" and b == "host"
			end,
			spawnOf = function()
				return "plot"
			end,
		})
		t.expect(Rules.visitSetting(Config, saves.host) == "friends", "default")
		t.expect(Rules.visitSetting({ social = { visits = "everyone" } }, {}) == "everyone", "spec")
		t.expect(
			visits.request("friend", "host") == "plot" and not visits.request("stranger", "host")
		)
		saves.host.visits = "everyone"
		t.expect(visits.request("stranger", "host") == "plot")
		saves.host.visits = "nobody"
		t.expect(not visits.request("friend", "host"))
		for _, setting in Visits.SETTINGS do
			t.expect(type(Rules.VISIT.setting[setting]) == "string", setting)
		end
	end)

	t.test(
		"the HUD's cash rolls to each balance through RewardFx, honouring reduced motion",
		function()
			local client = fs.readFile("templates/tycoon/src/client/init.client.luau")
			local _, sets = string.gsub(client, "cash%.Text =", "")
			t.expect(sets == 1, `cash text is set {sets} times; only the roller sets it`)
			t.expect(string.find(client, "RewardFx.roll(", 1, true) ~= nil, "cash never rolls")
			t.expect(
				string.find(client, "Accessibility.tween(settings", 1, true) ~= nil,
				"no motion pref"
			)
		end
	)

	t.test(
		"the session summary tallies confirmed actions and the gap to the next rebirth",
		function()
			local session = Rules.session()
			for _, event in { { "Collect", 40 }, { "Buy", -25 }, { "Jam", 0 }, { "Collect", 12 } } do
				Rules.record(session, event[1], event[2])
			end
			t.expect(session.cash == 52 and session.built == 1 and session.rebirths == 0)
			local lines = SessionHooks.summary(
				Rules.sessionGains(Config, session),
				Rules.sessionMilestone(30.5, 100)
			)
			local text = table.concat(lines, "|")
			t.expect(string.find(text, `+52 {Config.cash}`, 1, true) ~= nil, text)
			t.expect(string.find(text, "+1 builds", 1, true) ~= nil, text)
			t.expect(lines[#lines] == "70 to the next rebirth", text)
			local client = fs.readFile("templates/tycoon/src/client/init.client.luau")
			t.expect(
				string.find(client, "Rules.record(session", 1, true) ~= nil,
				"feel never tallied"
			)
		end
	)
end
