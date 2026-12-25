--!strict
-- Turns a spec's `promo` brief into a series of 5-10 short vertical clips, each a trailer plan
-- the same Remotion composition renders. Formats: hook -> payoff (one per moment), the rare
-- pull reveal, before/after, "rate my ...", and a challenge. Text comes from the spec only.
-- Comic timing beats on a shot (the renderer plays them): "zoom-punch" on a payoff,
-- "silence" (no whoosh) just before one, "freeze" (freeze-frame under the caption) and
-- "scratch" (record scratch on the cut). Anime-styled games (#208) also get a power-up reveal
-- with a "slow-mo" impact frame (white flash, footage at a third of the speed), a rival-arc mini
-- story with the comedy brief's rival, and "rate my pull".
local Moments = require("../../packages/framework/src/Moments")
local Plan = require("./plan")
local Tier = require("./tier")

export type Clip = { id: string, format: string, plan: Plan.Trailer }

local FPS = 30
local REVEALS = { ["rare-pull"] = true, hatch = true, evolution = true, tame = true }
local SHOWCASES = { milestone = true, finish = true, harvest = true, ["wave-clear"] = true }

local Clips = {}

-- `shots` are { kind, seconds, text, clip?, beat?, cue? }; frames are laid back to back. `cue`
-- is the promo moment kind a shot shows, so a capture timeline can line its footage up.
local function plan(spec: any, shots: { any }): Plan.Trailer
	local laid, from = {}, 0
	for _, shot in shots do
		local frames = shot[2] * FPS
		table.insert(laid, {
			kind = shot[1],
			from = from,
			frames = frames,
			text = shot[3],
			clip = shot[4],
			beat = shot[5],
			cue = shot[6],
		})
		from += frames
	end
	table.insert(
		laid,
		{ kind = "cta", from = from, frames = 2 * FPS, text = `Play {spec.name} on Roblox` }
	)
	local theme = spec.theme or {}
	return {
		fps = FPS,
		width = 1080,
		height = 1920,
		durationInFrames = from + 2 * FPS,
		title = spec.name,
		search = Plan.search(spec.name),
		ad = Plan.ad(spec),
		colors = { primary = theme.primary or "#4dabf7", accent = theme.accent or "#ffd43b" },
		shots = laid,
	}
end

local function find(moments: { any }, kinds: { [string]: boolean }): any
	for _, moment in moments do
		if kinds[moment.kind] then
			return moment
		end
	end
	return nil
end

function Clips.build(spec: any): { Clip }
	local promo = spec.promo
	local hooks, moments = promo.hooks, promo.moments
	local clips: { Clip } = {}
	local _, tier = Tier.of(spec) -- stock hook lines follow the audience tier (#206)
	local function add(format: string, shots: { any })
		if #clips < 10 then
			table.insert(clips, {
				id = `{spec.slug}-{#clips + 1}-{format}`,
				format = format,
				plan = plan(spec, shots),
			})
		end
	end
	for i, moment in moments do
		local hook = hooks[(i - 1) % #hooks + 1]
		add("hook-payoff", {
			{ "hook", 2, hook, `moment-{i}` },
			{ "moment", 4, moment.text, `moment-{i}`, "zoom-punch", moment.kind },
		})
	end
	local reveal = find(moments, REVEALS)
	if reveal then
		add("reveal", {
			{ "hook", 2, tier.hooks.reveal, "build-up", "silence" },
			{ "moment", 4, reveal.text, "reveal", "zoom-punch", reveal.kind },
		})
	end
	if spec.style == "anime" then
		-- A real transformation is the best power-up payoff; the cue lines it up with the footage.
		local burst = find(moments, { transform = true })
		local payoff = burst or reveal or find(moments, SHOWCASES) or moments[#moments]
		add("power-up", {
			{ "hook", 2, tier.hooks.powerUp, "build-up", "silence" },
			{ "moment", 3, payoff.text, "power-up", "slow-mo", burst and burst.kind },
		})
		local cast = spec.comedy and spec.comedy.cast or {}
		local rival = cast[2] or cast[1]
		add("rival-arc", {
			{ "hook", 2, if rival then `{rival.who} wants a rematch` else "The rematch", "rival" },
			{ "moment", 2, "Round 1", "round-1", "scratch" },
			{ "moment", 3, payoff.text, "round-2", "zoom-punch" },
		})
		if reveal then
			add("rate-my-pull", { { "hook", 5, "Rate my pull, 1 to 10", "reveal", "freeze" } })
		end
	end
	add(
		"before-after",
		{ { "hook", 3, "Before", "before" }, { "moment", 3, "After", "after", "scratch" } }
	)
	add("rate-my", { { "hook", 5, `Rate my {spec.name} setup, 1 to 10`, "showcase", "freeze" } })
	local showcase = find(moments, SHOWCASES) or moments[#moments]
	add("challenge", {
		{ "hook", 2, tier.hooks.challenge, "attempt", "silence" },
		{ "moment", 4, showcase.text, "attempt", "freeze", showcase.kind },
	})
	return clips
end

-- Three openings of one clip for A/B tests, ids `<clip-id>-a`, `-b` and `-c` so results map
-- back: a is the clip as planned; b opens on the next promo hook with the theme colours
-- swapped; c opens on the hook after that over the payoff's capture, 2 s in (a different first
-- frame).
function Clips.variants(spec: any, clip: Clip, n: number): { Clip }
	local hooks = spec.promo.hooks
	local function variant(letter: string, hook: string?, swap: boolean, payoffFrame: boolean): Clip
		local copy = table.clone(clip.plan)
		copy.shots = table.clone(copy.shots)
		local first = table.clone(copy.shots[1])
		first.text = hook or first.text
		if payoffFrame then
			first.clip = copy.shots[math.max(1, #copy.shots - 1)].clip
			first.start = 2
		end
		copy.shots[1] = first
		if swap then
			copy.colors = { primary = copy.colors.accent, accent = copy.colors.primary }
		end
		return { id = `{clip.id}-{letter}`, format = clip.format, plan = copy }
	end
	return {
		variant("a", nil, false, false),
		variant("b", hooks[n % #hooks + 1], true, false),
		variant("c", hooks[(n + 1) % #hooks + 1], false, true),
	}
end

-- Lines each cued shot up with its real moment in a capture timeline (Moments.stop() output):
-- the footage starts 1 s before the moment so the payoff lands on screen. Shots whose moment
-- never happened in the capture keep their start.
function Clips.cue(clip: Clip, timeline: { Moments.Moment }): Clip
	local copy = table.clone(clip.plan)
	copy.shots = table.clone(copy.shots)
	for i, shot in copy.shots do
		local t = shot.cue and Moments.first(timeline, shot.cue)
		if t then
			local cued = table.clone(shot)
			cued.start = math.max(0, t - 1)
			copy.shots[i] = cued
		end
	end
	return { id = clip.id, format = clip.format, plan = copy }
end

return Clips
