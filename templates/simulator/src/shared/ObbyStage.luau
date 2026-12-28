--!strict
-- Patchwork Climb (#1756 O1): the rebuilt Sky Obby's stages as data. A stage is 10
-- checkpoints of sections built from one modular kit (beams, gaps, spinners, bounce pads,
-- wind lifts, crumbling tiles); its tier sets how mean each piece is. Checkpoints are taken
-- in order only, deaths respawn at the last one, and stars come from time against par and
-- deaths. The weekly Stitch Tower is the same generator seeded by the week. Pure: the server
-- (O2), the stage builder (O3), the HUD (O4) and the specs all read this.
local ObbyStage = {}

ObbyStage.CHECKPOINTS = 10
ObbyStage.TIERS = 5
-- Kit pieces: seconds a clean run of one takes, and the tier it first appears at.
ObbyStage.KIT = table.freeze({
	pad = { time = 2, from = 1 },
	beam = { time = 3, from = 1 },
	gap = { time = 2.5, from = 1 },
	bounce = { time = 3, from = 2 },
	spin = { time = 4, from = 2 },
	wind = { time = 4, from = 3 },
	crumble = { time = 3, from = 4 },
})
ObbyStage.ORDER = table.freeze({ "pad", "beam", "gap", "bounce", "spin", "wind", "crumble" })
-- Per tier: beam width (studs), gap length (studs), spinner rpm, crumble delay (s).
ObbyStage.TUNE = table.freeze({
	{ beam = 4, gap = 6, rpm = 10, crumble = 1.5 },
	{ beam = 3.5, gap = 8, rpm = 14, crumble = 1.2 },
	{ beam = 3, gap = 10, rpm = 18, crumble = 1 },
	{ beam = 2.5, gap = 12, rpm = 22, crumble = 0.8 },
	{ beam = 2, gap = 14, rpm = 26, crumble = 0.6 },
})
ObbyStage.FLAG = table.freeze({ mouse = 1, touch = 2 }) -- checkpoint flag width scale: wider on touch
ObbyStage.PAR = 1.2 -- par is the clean run plus 20%

export type Section = { piece: string, count: number }
export type Stage = { n: number, tier: number, seed: number, sections: { Section }, par: number }
-- The HUD's slice of a Sync (O4 draws it): every number is the server's.
export type Hud = {
	stage: number,
	checkpoint: number,
	of: number,
	time: number,
	deaths: number,
	par: number,
}

local function rng(seed: number): () -> number
	local s = (math.floor(seed) * 2654435761) % 2147483647
	if s <= 0 then
		s += 2147483646
	end
	return function()
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
end

-- A stage's tier: zone `n` climbs one tier every 3 stages, capped.
function ObbyStage.tier(n: number): number
	return math.clamp(1 + (n - 1) // 3, 1, ObbyStage.TIERS)
end

-- Stage `n` from `seed`: 10 sections (one per checkpoint) of pieces the tier allows, never
-- the same piece twice running, with the newest piece the tier unlocks at least once.
function ObbyStage.stage(n: number, seed: number): Stage
	local tier, r = ObbyStage.tier(n), rng(seed * 977 + n)
	local open = {}
	for _, id in ObbyStage.ORDER do
		if ObbyStage.KIT[id].from <= tier then
			table.insert(open, id)
		end
	end
	local sections, seen, last, par = {}, {}, nil, 0
	for i = 1, ObbyStage.CHECKPOINTS do
		local id = open[1 + math.floor(r() * #open)]
		if id == last then
			id = open[(table.find(open, id) :: number) % #open + 1]
		end
		if i == ObbyStage.CHECKPOINTS and not seen[open[#open]] then
			id = open[#open] -- the tier's newest piece always shows up
		end
		local count = 2 + math.floor(r() * (1 + tier))
		table.insert(sections, { piece = id, count = count })
		par += ObbyStage.KIT[id].time * count
		seen[id], last = true, id
	end
	return {
		n = n,
		tier = tier,
		seed = seed,
		sections = sections,
		par = math.ceil(par * ObbyStage.PAR),
	}
end

-- The weekly Stitch Tower's floor `f`: an endless climb, every player on the same seed.
function ObbyStage.tower(week: number, f: number): Stage
	return ObbyStage.stage(f, week * 7919)
end

-- Whether touching checkpoint `k` counts, after `last`: in order only, no skipping ahead.
function ObbyStage.reach(last: number, k: number): boolean
	return k == last + 1 and k <= ObbyStage.CHECKPOINTS
end

-- Stars for a finished run: 3 at par with at most 1 death, 2 within 1.5 x par and 4 deaths.
function ObbyStage.stars(stage: Stage, time: number, deaths: number): number
	if time <= stage.par and deaths <= 1 then
		return 3
	elseif time <= stage.par * 1.5 and deaths <= 4 then
		return 2
	end
	return 1
end

return table.freeze(ObbyStage)
