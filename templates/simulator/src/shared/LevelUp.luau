--!strict
-- LevelUp (#1185, part of the #1175 UI upgrade): the pure rules of the level-up celebration.
-- The server sets the Upgrade attribute; the client only reacts to it. plan() turns a climb
-- from one level to another into what the moment shows: the new level, the ribbon kicker on a
-- milestone, and up to two reward chips (the per-tap bonus gained, and the new kite when the
-- climb crosses a kite tier). shouldPlay() keeps a save load or a place hop (the attribute
-- jumping from 0 to the saved level) from celebrating: only a buy the player just asked for.
-- Require-free, so Lune specs load it as is.

local LevelUp = {}

-- Player-facing strings (the HardcodedUi gate, #156): one table so it can be translated.
LevelUp.TEXT = table.freeze({
	ribbon = "Level %d",
	milestone = "Milestone!", -- the kicker over the ribbon on every `every`th level
	perTap = "+%d%% %s per tap", -- the bonus this climb added (Rules.HUD_TEXT.upgradeWhat)
	kite = "New kite: %s",
	skip = "Skip", -- the Actions title (its touch target is the celebration itself)
})

-- Seconds from the start of each beat: the badge pops and spins, the ribbon unfurls, the
-- confetti bursts, the chips land one by one, then it all folds away. Under 2 s in total.
LevelUp.BEATS = table.freeze({
	badge = 0,
	ribbon = 0.12,
	confetti = 0.2,
	chips = 0.3,
	chipStep = 0.08,
	out = 1.45,
	done = 1.6,
})
-- Reduced motion or Lite: no spin, confetti or fly-in, a still card held long enough to read.
LevelUp.STILL_HOLD = 1.6
-- A level change only celebrates within this many seconds of the player's own Upgrade ask.
LevelUp.ASK_WINDOW = 5
-- Confetti pieces per burst (FxPool.BUDGET.particles caps it): more for a milestone.
LevelUp.CONFETTI = table.freeze({ normal = 6, milestone = 8 })

export type Plan = {
	level: number, -- the level shown (the HUD's `Lv`: the Upgrade attribute + 1)
	milestone: boolean,
	kicker: string?,
	ribbon: string,
	chips: { string },
	confetti: number,
	spins: number, -- whole turns the badge makes as it pops
}

-- Whether the Upgrade attribute moving from `from` to `to` is the player's buy (asked at
-- `askedAt`, nil when never) rather than a save load.
function LevelUp.shouldPlay(from: number, to: number, askedAt: number?, now: number): boolean
	return to > from and askedAt ~= nil and now - askedAt <= LevelUp.ASK_WINDOW
end

-- The celebration for climbing from `from` to `to` (Upgrade attribute values), or nil when it
-- did not climb. `bonus` is Config.upgrade.bonus, `every` Rules.UPGRADE_MILESTONE and `tiers`
-- the game's KiteTiers.TIERS, if it has any.
function LevelUp.plan(o: {
	from: number,
	to: number,
	bonus: number,
	every: number,
	currency: string,
	tiers: { { at: number, name: string } }?,
}): Plan?
	if o.to <= o.from then
		return nil
	end
	local milestone = false
	for l = o.from + 1, o.to do
		milestone = milestone or l % o.every == 0
	end
	local gained = math.floor(o.bonus * 100 * (o.to - o.from) + 0.5)
	local chips = { string.format(LevelUp.TEXT.perTap, gained, o.currency) }
	local newest
	local tiers: { { at: number, name: string } } = o.tiers or {}
	for _, tier in tiers do
		if tier.at > o.from and tier.at <= o.to then
			newest = tier -- tiers climb in order: the last one crossed is the kite now flown
		end
	end
	if newest then
		table.insert(chips, string.format(LevelUp.TEXT.kite, newest.name))
	end
	return {
		level = o.to + 1,
		milestone = milestone,
		kicker = if milestone then LevelUp.TEXT.milestone else nil,
		ribbon = string.format(LevelUp.TEXT.ribbon, o.to + 1),
		chips = chips,
		confetti = if milestone then LevelUp.CONFETTI.milestone else LevelUp.CONFETTI.normal,
		spins = if milestone then 2 else 1,
	}
end

return table.freeze(LevelUp)
