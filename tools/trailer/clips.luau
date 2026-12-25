--!strict
-- Turns a spec's `promo` brief into a series of 5-10 short vertical clips, each a trailer plan
-- the same Remotion composition renders. Formats: hook -> payoff (one per moment), the rare
-- pull reveal, before/after, "rate my ...", and a challenge. Text comes from the spec only.
local Plan = require("./plan")

export type Clip = { id: string, format: string, plan: Plan.Trailer }

local FPS = 30
local REVEALS = { ["rare-pull"] = true, hatch = true, evolution = true, tame = true }
local SHOWCASES = { milestone = true, finish = true, harvest = true, ["wave-clear"] = true }

local Clips = {}

-- `shots` are { kind, seconds, text, clip? }; frames are laid back to back.
local function plan(spec: any, shots: { any }): Plan.Trailer
	local laid, from = {}, 0
	for _, shot in shots do
		local frames = shot[2] * FPS
		table.insert(
			laid,
			{ kind = shot[1], from = from, frames = frames, text = shot[3], clip = shot[4] }
		)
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
		add(
			"hook-payoff",
			{ { "hook", 2, hook, `moment-{i}` }, { "moment", 4, moment.text, `moment-{i}` } }
		)
	end
	local reveal = find(moments, REVEALS)
	if reveal then
		add(
			"reveal",
			{ { "hook", 2, "Wait for it...", "build-up" }, { "moment", 4, reveal.text, "reveal" } }
		)
	end
	add("before-after", { { "hook", 3, "Before", "before" }, { "moment", 3, "After", "after" } })
	add("rate-my", { { "hook", 5, `Rate my {spec.name} setup, 1 to 10`, "showcase" } })
	local showcase = find(moments, SHOWCASES) or moments[#moments]
	add(
		"challenge",
		{ { "hook", 2, "Can you do this?", "attempt" }, { "moment", 4, showcase.text, "attempt" } }
	)
	return clips
end

return Clips
