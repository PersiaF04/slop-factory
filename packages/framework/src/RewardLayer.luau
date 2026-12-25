--!strict
-- The reward feedback layer (#295 part 18): what plays when a reward lands — a rolling
-- counter that never jumps, the gain flying to it, a rarity-coloured reveal card with a
-- slow-mo build for rare pulls, and the server-wide toast for another player's rare.
-- Pure view maths a client binds to Instances; reduced motion and low-end devices soften it.

local Accessibility = require("./Accessibility")
local Feedback = require("./Feedback")

export type Settings = Accessibility.Settings
export type Item = { name: string, rarity: string, color: string, rare: boolean }
export type Card = { text: string, color: string, seconds: number, slowmo: number, particles: number }
export type Fly = { text: string, seconds: number }

local RewardLayer = {}

RewardLayer.ROLL_PER_SECOND = 3 -- a counter approaches its value at this rate
RewardLayer.SNAP_BELOW = 1 -- closer than this, a counter rests on the real value
RewardLayer.SLOWMO_SECONDS = 1.2 -- the slow-mo build on a rare reveal
RewardLayer.CARD_SECONDS = 2.5
RewardLayer.FLY_SECONDS = 0.5

-- The toast for another player's rare pull, translated through the string table.
RewardLayer.TEXT = {
	pulled = "%s pulled a rare %s!",
}

-- A counter's shown value, rolling toward `target` — never a jump.
function RewardLayer.roll(shown: number, target: number, dt: number): number
	local next = shown + (target - shown) * math.min(1, dt * RewardLayer.ROLL_PER_SECOND)
	if math.abs(target - next) < RewardLayer.SNAP_BELOW then
		return target
	end
	return next
end

-- The gain that flies to its counter: "+1.2K" text and the tween's seconds.
function RewardLayer.fly(amount: number, settings: Settings?): Fly
	return {
		text = Feedback.short(amount),
		seconds = Accessibility.tween(
			settings or Accessibility.defaults(),
			RewardLayer.FLY_SECONDS
		),
	}
end

-- The reveal card for a pulled item: rarity-coloured, slow-mo for a rare unless the
-- player asked for reduced motion.
function RewardLayer.card(item: Item, settings: Settings?, lowEnd: boolean?): Card
	local prefs = settings or Accessibility.defaults()
	return {
		text = `{item.name} ({item.rarity})`,
		color = item.color,
		seconds = Accessibility.tween(prefs, RewardLayer.CARD_SECONDS),
		slowmo = if item.rare and not prefs.reducedMotion then RewardLayer.SLOWMO_SECONDS else 0,
		particles = if lowEnd then 6 elseif item.rare then 40 else 14,
	}
end

-- The server-wide toast for another player's rare pull (social proof); nil otherwise.
function RewardLayer.toast(player: string, item: Item): string?
	if not item.rare then
		return nil
	end
	return string.format(RewardLayer.TEXT.pulled, player, item.name)
end

return RewardLayer
