--!strict
-- Pure tycoon rules: plot claims, build buttons, dropper income, the collector, idle
-- income, passes and rebirth.
-- data.built[id] = true for every bought button; data.pending is cash waiting in the collector.

local Rules = {}

-- Gives `owner` the first free plot (plots[i] is its owner or false); one plot per owner.
function Rules.claim(plots: { any }, owner: any): number?
	if table.find(plots, owner) then
		return nil
	end
	local index = table.find(plots, false)
	if index then
		plots[index] = owner
	end
	return index
end

-- Frees the owner's plot when they leave; returns its index.
function Rules.release(plots: { any }, owner: any): number?
	local index = table.find(plots, owner)
	if index then
		plots[index] = false
	end
	return index
end

Rules.PLOT_SIZE = 100
Rules.PLOT_GAP = 20

-- Plot `index`'s centre, side by side along X.
function Rules.plotOrigin(index: number): { number }
	return { (index - 1) * (Rules.PLOT_SIZE + Rules.PLOT_GAP), 0, 0 }
end

-- Button `index` of a plot: its pad near the front edge and what it builds behind it,
-- relative to the plot's centre, one 10-stud lane per button.
function Rules.slot(index: number): (number, { number }, { number })
	local x = (index - 1) * 10 - Rules.PLOT_SIZE / 2 + 10
	return x, { x, 1, Rules.PLOT_SIZE / 2 - 10 }, { x, 4, 0 }
end

function Rules.button(config: any, id: string): any
	for _, button in config.buttons do
		if button.id == id then
			return button
		end
	end
	return nil
end

-- A button is shown (and buyable) once its requirement is built and until it is bought.
function Rules.available(config: any, data: any, id: string): boolean
	local button = Rules.button(config, id)
	local built = data.built or {}
	return button ~= nil and not built[id] and (button.requires == nil or built[button.requires])
end

-- Buys a button with the cash currency through the economy ledger, once.
function Rules.buy(config: any, economy: any, owner: any, data: any, id: string): (boolean, string?)
	if not Rules.available(config, data, id) then
		return false, "not available"
	end
	local cost = Rules.button(config, id).cost
	local ok, reason =
		economy:apply(owner, data, { currency = config.cash, amount = -cost, reason = "Shop" })
	if ok then
		data.built = data.built or {}
		data.built[id] = true
	end
	return ok, reason
end

-- Cash the built droppers drop at whole second `second`, scaled and floored.
function Rules.drops(config: any, data: any, second: number, multiplier: number): number
	local total = 0
	for _, button in config.buttons do
		if
			button.kind == "dropper"
			and (data.built or {})[button.id]
			and second % button.interval == 0
		then
			total += button.value
		end
	end
	return math.floor(total * multiplier)
end

-- Collecting moves the collector's cash into the balance in one ledger entry.
function Rules.collect(config: any, economy: any, owner: any, data: any): number
	local pending = data.pending or 0
	if pending <= 0 then
		return 0
	end
	local ok = economy:apply(
		owner,
		data,
		{ currency = config.cash, amount = pending, reason = "Gameplay" }
	)
	if not ok then
		return 0
	end
	data.pending = 0
	return pending
end

-- Cash per second of the built droppers, before multipliers.
function Rules.perSecond(config: any, data: any): number
	local total = 0
	for _, button in config.buttons do
		if button.kind == "dropper" and (data.built or {})[button.id] then
			total += button.value / button.interval
		end
	end
	return total
end

-- One second of play: droppers pay into the collector; Auto Collect owners bank it at once.
function Rules.tick(
	config: any,
	economy: any,
	owner: any,
	data: any,
	second: number,
	multiplier: number,
	autoCollect: boolean
)
	data.pending = (data.pending or 0) + Rules.drops(config, data, second, multiplier)
	if autoCollect then
		Rules.collect(config, economy, owner, data)
	end
end

-- Idle income: while away the base earns `idle.rate` of its usual pay into the collector,
-- for at most `idle.maxOfflineSeconds`. A clock that went backwards pays nothing.
function Rules.offline(config: any, data: any, now: number, multiplier: number): number
	local away = math.clamp(now - (data.lastSeen or now), 0, config.idle.maxOfflineSeconds)
	local amount = math.floor(Rules.perSecond(config, data) * away * config.idle.rate * multiplier)
	data.pending = (data.pending or 0) + amount
	data.lastSeen = now
	return amount
end

-- Owned pass perks (`owns(passId)`): summed cash bonus and whether collecting is automatic.
function Rules.perks(config: any, owns: (passId: number) -> boolean): (number, boolean)
	local bonus, autoCollect = 0, false
	for _, pass in config.monetization.passes do
		if owns(pass.id) then
			bonus += pass.perk.bonus or 0
			autoCollect = autoCollect or pass.perk.autoCollect == true
		end
	end
	return bonus, autoCollect
end

-- Cash multiplier, the same stack as Multipliers.total: rebirth, cash-pass, event and friend
-- sources multiply. The rebirth bonus compounds (x1.1 a rebirth at 0.1) so it keeps pace with the
-- rebirth cost's growth over days of play instead of falling behind it.
function Rules.multiplier(
	config: any,
	data: any,
	passBonus: number,
	eventBoost: number?,
	friendBonus: number?
): number
	local rebirth = (1 + config.rebirth.bonusPerRebirth) ^ (data.rebirths or 0)
	return rebirth * (1 + passBonus) * (1 + (eventBoost or 0)) * (1 + (friendBonus or 0))
end

-- The HUD's co-play line: the friend bonus now, or what each friend who joins would add.
function Rules.social(config: any, friendBonus: number): string
	local spec = config.social and config.social.friendBonus
	if friendBonus > 0 then
		return `Friends here: +{math.floor(friendBonus * 100 + 0.5)}% {config.cash}`
	end
	return if spec then `Play with friends: +{math.floor(spec.perFriend * 100 + 0.5)}% each` else ""
end

-- The weekend boost at `now` (0 on weekdays), from framework LiveEvents' weekend preset.
-- Also returns when the running weekend ends (unix seconds), for the banner's countdown.
function Rules.eventBoost(config: any, liveEvents: any, now: number): (number, number?)
	local running =
		liveEvents.active(liveEvents.weekends(now - 2 * 86400, 1, config.returns.weekend), now)
	return #running * config.returns.weekend, if running[1] then running[1].endsAt else nil
end

-- The HUD's return hooks: the streak day with tomorrow's reward, and the weekend boost if on,
-- with `left` (a countdown such as "1d 4h") until it ends.
function Rules.returns(config: any, data: any, boost: number, left: string?): (string, string)
	local streak = if data.daily then data.daily.streak else 0
	-- The spec's liveops streak pays the rewards (LiveOps); older configs keep returns.daily.
	local rewards = if config.liveops and config.liveops.streak
		then config.liveops.streak.rewards
		else config.returns.daily
	local tomorrow = Rules.abbreviate(rewards[streak % #rewards + 1])
	local ends = if left then `, ends in {left}` else ""
	local event = if boost > 0 then `Weekend: x{1 + boost} {config.cash}{ends}` else ""
	return `Streak day {streak}: {tomorrow} tomorrow`, event
end

-- The "while you were away" line on return: what idle income left in the collector, shown only
-- after a real break (a minute or more) that earned something.
function Rules.away(config: any, amount: number, seconds: number): string?
	if seconds < 60 or amount <= 0 then
		return nil
	end
	return `While you were away: +{Rules.abbreviate(amount)} {config.cash} in your collector`
end

-- After a successful Rebirth.perform the base is torn down to build again.
function Rules.teardown(data: any)
	data.built = {}
	data.pending = 0
end

-- Short number for small screens: 999, 1.2K, 3.4M, 5.6B, 7.8T.
function Rules.abbreviate(n: number): string
	local units = { T = 1e12, B = 1e9, M = 1e6, K = 1e3 }
	for _, suffix in { "T", "B", "M", "K" } do
		if math.abs(n) >= units[suffix] then
			return string.format("%.1f%s", math.floor(n / units[suffix] * 10) / 10, suffix)
		end
	end
	return tostring(math.floor(n))
end

-- Goal rail progress (framework GoalRail): a stable id for the next goal (the cheapest button
-- on show, else the rebirth) with its share of `balance`, and the next rebirth's share.
function Rules.progress(config: any, data: any, rebirthCost: number, balance: number)
	local best = nil
	for _, button in config.buttons do
		if Rules.available(config, data, button.id) and (not best or button.cost < best.cost) then
			best = button
		end
	end
	local rebirth = `rebirth{(data.rebirths or 0) + 1}`
	local cost = if best then best.cost else rebirthCost
	local function share(of: number): number
		return if of <= 0 then 1 else math.min(1, balance / of)
	end
	return if best then best.id else rebirth, share(cost), share(rebirthCost)
end

-- Attention cues (framework Cues, passed in as `cues`): a pulse on Rebirth once it is affordable,
-- a dot on the collector once it holds enough for the next goal, and the idle nudge on the goal
-- rail. Each clears by itself when acted on (rebirth spends the cash, collecting empties it).
-- view: { cash, pending, rebirthCost, goalId, goalProgress }.
function Rules.cues(cues: any, state: any, view: any): { any }
	local list = {}
	if view.cash >= view.rebirthCost then
		table.insert(list, cues.upgrade("rebirth"))
	end
	if view.pending > 0 and view.goalProgress >= 1 and view.cash < view.rebirthCost then
		table.insert(list, cues.dot(`collect:{view.goalId}`, "collector"))
	end
	local nudge = cues.nudge(state, "goal")
	if nudge then
		table.insert(list, nudge)
	end
	return cues.visible(state, list)
end

-- How long `cost` is at `rate` cash a second from `balance`: "ready", "40s", "3m", or "?" with
-- no income yet.
function Rules.eta(cost: number, balance: number, rate: number): string
	if balance >= cost then
		return "ready"
	elseif rate <= 0 then
		return "?"
	end
	local seconds = math.ceil((cost - balance) / rate)
	return if seconds < 60 then `{seconds}s` else `{math.ceil(seconds / 60)}m`
end

-- The HUD's two goals (server-built, so the text comes from the spec): the cheapest button on
-- show, or the rebirth once the base is done, and the next rebirth as the longer goal. Each says
-- its cost and how far away it is at the base's current `rate` from `balance`.
function Rules.goals(
	config: any,
	data: any,
	rebirthCost: number,
	balance: number,
	rate: number
): (string, string)
	local best
	for _, button in config.buttons do
		if Rules.available(config, data, button.id) and (not best or button.cost < best.cost) then
			best = button
		end
	end
	local function goal(what: string, cost: number): string
		return `{what}: {Rules.abbreviate(cost)} ({Rules.eta(cost, balance, rate)})`
	end
	local rebirth = goal(`Rebirth {(data.rebirths or 0) + 1}`, rebirthCost)
	local bonus = `+{math.floor(config.rebirth.bonusPerRebirth * 100)}% {config.cash}`
	return if best then goal(`Build {best.name}`, best.cost) else rebirth, `{rebirth} for {bonus}`
end

-- Global board rows for the HUD: the top `entries` ({ rank, name, score }), then the viewer's
-- own row with how many more rebirths pass the next rank above them.
function Rules.boardRows(entries: { any }, userId: number, score: number): { string }
	local rows, listed, above = {}, false, nil
	for _, entry in entries do
		listed = listed or entry.userId == userId
		above = if entry.score > score then entry else above
		table.insert(rows, `#{entry.rank} {entry.name} {Rules.abbreviate(entry.score)}`)
	end
	if not listed then
		local you = `You {Rules.abbreviate(score)}`
		table.insert(
			rows,
			if above then `{you}  +{above.score - score + 1} to #{above.rank}` else you
		)
	end
	return rows
end

-- Game feel: a pad the owner can't afford jams (a funny fail), at most once every JAM_SECONDS
-- per player so standing on it doesn't spam.
Rules.JAM_SECONDS = 3
function Rules.jams(lastJam: number?, now: number): boolean
	return lastJam == nil or now - lastJam >= Rules.JAM_SECONDS
end

-- Session summary (#295 part 20): this session's tally, counted from the server's confirmed
-- feel events, and the gap to the next rebirth, for SessionHooks.summary.
Rules.SESSION = {
	button = "This session",
	built = "builds",
	rebirths = "rebirths",
	milestone = "the next rebirth",
}
function Rules.session(): { cash: number, built: number, rebirths: number }
	return { cash = 0, built = 0, rebirths = 0 }
end
function Rules.record(session: any, action: string, amount: number)
	if action == "Collect" and amount > 0 then
		session.cash += amount
	elseif action == "Buy" then
		session.built += 1
	elseif action == "Rebirth" then
		session.rebirths += 1
	end
end
function Rules.sessionGains(config: any, session: any): { [string]: number }
	return {
		[config.cash] = session.cash,
		[Rules.SESSION.built] = session.built,
		[Rules.SESSION.rebirths] = session.rebirths,
	}
end
function Rules.sessionMilestone(balance: number, rebirthCost: number): any
	return { name = Rules.SESSION.milestone, progress = math.floor(balance), needed = rebirthCost }
end

-- Visits (social.visits): the host's own choice, else the spec's default, else friends.
function Rules.visitSetting(config: any, data: any): string
	return data.visits or (config.social and config.social.visits) or "friends"
end

-- Build pads and the collector answer only their plot's owner, so a visitor just looks.
function Rules.ownerTouch(hitModel: any, ownerCharacter: any): boolean
	return ownerCharacter ~= nil and hitModel == ownerCharacter
end

Rules.VISIT = {
	visit = "Visit a plot",
	setting = {
		everyone = "Visitors: everyone",
		friends = "Visitors: friends",
		nobody = "Visitors: nobody",
	},
}

-- Defaults for a new save, derived from the config.
function Rules.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	-- daily: the last claimed streak day (-1 = never) and count, as LiveOps.defaults().
	return {
		currencies = currencies,
		built = {},
		pending = 0,
		rebirths = 0,
		daily = { day = -1, streak = 0 },
	}
end

-- Save migrations: v2 holds the daily streak in the defaults (a save that already claimed
-- one keeps it).
Rules.migrations = {
	[1] = function(data: any): any
		data.daily = data.daily or { day = -1, streak = 0 }
		return data
	end,
}

return Rules
