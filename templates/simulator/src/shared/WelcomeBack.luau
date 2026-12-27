--!strict
-- WelcomeBack (#1187, part of the #1175 UI upgrade): the pure rules of the welcome-back card.
-- On join the server works out the away pay (Rules.offline plus a banked AFK pot) and HOLDS
-- it instead of granting it at once; the card counts it up and the player claims it. A player
-- who owns the pass that doubles Breeze (an existing pass, never a new one) claims x2. The
-- server pays a held card on its own after AUTO_CLAIM seconds or on leave, so the pay is
-- never lost. Only the server's numbers are ever granted: the client sends a claim intent.
-- Require-free, so Lune specs load it as is.

local WelcomeBack = {}

-- Player-facing strings (the HardcodedUi gate, #156): whole phrases with placeholders, one
-- table, LocalizationService-ready.
WelcomeBack.TEXT = table.freeze({
	title = "Welcome back!",
	away = "Away for %s", -- a duration below
	earned = "Your kite kept flying", -- the kicker over the count-up
	hours = "%dh %02dm",
	minutes = "%dm",
	moment = "a moment", -- under a minute (only a banked AFK pot pays then)
	claim = "Claim",
	claimDouble = "Claim x2",
	stamp = "x2", -- the pass stamp that slams onto the number
	pass = "%s doubles it", -- the stamp's caption: the pass's spec name
	streak = "Day %d streak", -- returning player's active daily streak
	streakReady = "Day %d streak · +%s ready", -- daily streak reward waiting to claim
})

-- Seconds from the card's open: the Counter starts counting up the pay, the x2 stamp slams
-- on as it lands and the number counts on to the doubled pay, then the claim button pops
-- (sooner without a stamp). AUTO_CLAIM: the server pays an unclaimed card after this long.
WelcomeBack.BEATS = table.freeze({ count = 0.15, stamp = 1.1, button = 0.9, buttonX2 = 1.5 })
WelcomeBack.AUTO_CLAIM = 45
WelcomeBack.CLAIM_WAIT = 3 -- the card folds if the server never answers a claim (it still pays)
WelcomeBack.FACTOR = 2

-- Seconds away that pay, as Rules.offline counts them: capped at `offline.cap`, 0 for a new
-- save (lastSeen 0), a clock gone back or a gap under `offline.min`.
function WelcomeBack.awaySeconds(lastSeen: number, now: number, offline: any): number
	local away = math.min(now - lastSeen, offline.cap)
	if lastSeen <= 0 or away < offline.min then
		return 0
	end
	return away
end

-- "2h 05m", "14m", or "a moment".
function WelcomeBack.duration(seconds: number): string
	local minutes = seconds // 60
	if minutes < 1 then
		return WelcomeBack.TEXT.moment
	elseif minutes < 60 then
		return string.format(WelcomeBack.TEXT.minutes, minutes)
	end
	return string.format(WelcomeBack.TEXT.hours, minutes // 60, minutes % 60)
end

-- The pass that doubles Breeze income (perk.bonus 1) doubles the away pay too: its id and
-- name, or nil when the game sells none. A pending pass (id 0) never counts.
function WelcomeBack.doublePass(config: any): (number?, string?)
	local passes = config.monetization and config.monetization.passes or {}
	for _, pass in passes do
		if pass.id ~= 0 and pass.perk and pass.perk.bonus == 1 then
			return pass.id, pass.name
		end
	end
	return nil, nil
end

export type Held = { amount: number, seconds: number, double: boolean, at: number }

-- The away pay the server holds for the card: nil when there is nothing to pay.
function WelcomeBack.hold(amount: number, seconds: number, double: boolean, now: number): Held?
	if amount <= 0 then
		return nil
	end
	return { amount = amount, seconds = seconds, double = double, at = now }
end

-- What a claim pays: the held amount, doubled when the held card offered x2 and the player
-- still owns the pass. The caller clears the hold, so a second claim pays nothing.
function WelcomeBack.payout(held: Held, ownsNow: boolean): number
	return if held.double and ownsNow then held.amount * WelcomeBack.FACTOR else held.amount
end

-- Whether the server should pay a held card the player never claimed.
function WelcomeBack.due(held: Held, now: number): boolean
	return now - held.at >= WelcomeBack.AUTO_CLAIM
end

export type Plan = {
	title: string,
	away: string,
	streak: string?,
	kicker: string,
	amount: number, -- what the count-up reaches first
	total: number, -- what it settles on (x2 when offered)
	stamp: string?,
	caption: string?,
	button: string,
}

-- The daily streak line on the welcome-back card, or nil when the player has no streak yet.
function WelcomeBack.streakLine(day: number?, rewardText: string?): string?
	if not day or day <= 0 then
		return nil
	end
	if rewardText then
		return string.format(WelcomeBack.TEXT.streakReady, day, rewardText)
	end
	return string.format(WelcomeBack.TEXT.streak, day)
end

-- The card for a held pay the server sent (`amount`, `seconds`, `double`); `passName` names
-- the doubling pass for the stamp's caption, `streak` carries the player's daily streak.
function WelcomeBack.plan(
	amount: number,
	seconds: number,
	double: boolean,
	passName: string?,
	streak: { day: number, rewardText: string? }?
): Plan
	local T = WelcomeBack.TEXT
	return {
		title = T.title,
		away = string.format(T.away, WelcomeBack.duration(seconds)),
		streak = streak and WelcomeBack.streakLine(streak.day, streak.rewardText),
		kicker = T.earned,
		amount = amount,
		total = if double then amount * WelcomeBack.FACTOR else amount,
		stamp = if double then T.stamp else nil,
		caption = if double and passName then string.format(T.pass, passName) else nil,
		button = if double then T.claimDouble else T.claim,
	}
end

return table.freeze(WelcomeBack)
