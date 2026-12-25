--!strict
-- Game-feel kit (#295): every core action answers with a sound, a particle burst, a screen
-- punch or tween, and a number pop. plan() is pure so Lune can test it; play() (next part) builds
-- Instances on the client. Sounds are engine-bundled defaults (rbxasset://), overridable.

local Accessibility = require("./Accessibility")

local Feedback = {}

export type Kind = "tap" | "reward" | "wow" | "fail"
export type Preset = { sound: string, speed: number, particles: number, punch: number, pop: number }
export type Plan = {
	sound: string,
	speed: number,
	particles: number,
	punch: number,
	tween: number,
	pop: { text: string, scale: number }?,
}

-- tap: any button; reward: currency or item in; wow: rare drop, evolve, transform; fail: the
-- comedy block's funny fails, a wobble rather than a hit.
Feedback.PRESETS = {
	tap = {
		sound = "rbxasset://sounds/electronicpingshort.wav",
		speed = 1.3,
		particles = 6,
		punch = 0,
		pop = 1,
	},
	reward = {
		sound = "rbxasset://sounds/electronicpingshort.wav",
		speed = 1,
		particles = 14,
		punch = 0.15,
		pop = 1.2,
	},
	wow = {
		sound = "rbxasset://sounds/victory.wav",
		speed = 1,
		particles = 40,
		punch = 0.6,
		pop = 1.8,
	},
	fail = {
		sound = "rbxasset://sounds/collide.wav",
		speed = 0.8,
		particles = 8,
		punch = 0.3,
		pop = 1,
	},
} :: { [Kind]: Preset }

local SUFFIXES = { "", "K", "M", "B", "T", "Qa" }

-- "+1.2K" style text for a gain (or "-30" for a loss).
function Feedback.short(amount: number): string
	local size, tier = math.abs(amount), 1
	while size >= 1000 and tier < #SUFFIXES do
		size, tier = size / 1000, tier + 1
	end
	local digits = if tier == 1 or size >= 100
		then string.format("%d", math.floor(size))
		else string.format("%.1f", size)
	return `{if amount < 0 then "-" else "+"}{(string.gsub(digits, "%.0$", ""))}{SUFFIXES[tier]}`
end

-- What to play for `kind`: bigger amounts pop bigger (capped), and the player's motion
-- settings and a low-end device drop the shake, tween and most particles.
function Feedback.plan(
	kind: Kind,
	amount: number?,
	settings: Accessibility.Settings?,
	lowEnd: boolean?
): Plan
	local preset = Feedback.PRESETS[kind]
	assert(preset, `unknown feedback kind {kind}`)
	local prefs = settings or Accessibility.defaults()
	local pop = nil
	if amount and amount ~= 0 then
		local grow = 1 + 0.12 * math.log10(math.max(math.abs(amount), 1))
		pop = { text = Feedback.short(amount), scale = math.min(preset.pop * grow, 2.5) }
	end
	return {
		sound = preset.sound,
		speed = preset.speed,
		particles = if lowEnd then math.ceil(preset.particles / 4) else preset.particles,
		punch = if lowEnd then 0 else Accessibility.shake(prefs, preset.punch),
		tween = Accessibility.tween(prefs, 0.12 + preset.punch * 0.2),
		pop = pop,
	}
end

return Feedback
