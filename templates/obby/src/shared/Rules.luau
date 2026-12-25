--!strict
-- Pure obby rules: stage layout from the spec, checkpoints and skips. data.stage is the
-- last checkpoint reached (1 = start), data.best the highest ever.

export type Part = { size: { number }, offset: { number } }

local Rules = {}

function Rules.defaults(): { [string]: any }
	return { stage = 1, best = 1 }
end

-- Built-in stage modules: platforms relative to the stage origin (studs), ending near z = 40.
Rules.MODULES = {
	steps = {
		{ size = { 8, 1, 6 }, offset = { 0, 2, 10 } },
		{ size = { 8, 1, 6 }, offset = { 0, 4, 22 } },
	},
	gap = { { size = { 10, 1, 10 }, offset = { 0, 1, 18 } } },
	beam = { { size = { 2, 1, 28 }, offset = { 0, 1, 20 } } },
	zigzag = {
		{ size = { 6, 1, 6 }, offset = { -6, 2, 10 } },
		{ size = { 6, 1, 6 }, offset = { 6, 3, 20 } },
		{ size = { 6, 1, 6 }, offset = { -6, 4, 30 } },
	},
}
Rules.STAGE_LENGTH = 48
Rules.STAGE_RISE = 5

-- Stage `index`'s origin; its checkpoint pad sits at the origin of the next stage.
function Rules.origin(index: number): { number }
	return { 0, (index - 1) * Rules.STAGE_RISE, (index - 1) * Rules.STAGE_LENGTH }
end

-- Every stage's parts in world offsets, failing on unknown modules.
function Rules.layout(config: any): { { Part } }
	local stages = {}
	for index, kind in config.stages do
		local module = Rules.MODULES[kind]
		assert(module, `stages[{index}]: unknown module {kind}`)
		local origin, parts = Rules.origin(index), {}
		for _, part in module do
			local o = part.offset
			table.insert(parts, {
				size = part.size,
				offset = { origin[1] + o[1], origin[2] + o[2], origin[3] + o[3] },
			})
		end
		table.insert(stages, parts)
	end
	return stages
end

-- Checkpoint pads: 1 at the start, one at the start of each later stage, the last one at the finish.
function Rules.checkpoints(config: any): { { number: number, position: { number } } }
	local pads = {}
	for number = 1, #config.stages + 1 do
		table.insert(pads, { number = number, position = Rules.origin(number) })
	end
	return pads
end

-- A touched checkpoint counts only if it is the next one: no skipping ahead by falling
-- or flinging onto a later pad. Returns true when the player advanced.
function Rules.reach(data: any, checkpoint: number, total: number): boolean
	if checkpoint ~= (data.stage or 1) + 1 or checkpoint > total + 1 then
		return false
	end
	data.stage = checkpoint
	data.best = math.max(data.best or 1, checkpoint)
	return true
end

-- Label for the stage counter, e.g. "Stage 3 / 8" or "Finished!".
function Rules.stageLabel(stage: number, total: number): string
	return if stage > total then "Finished!" else `Stage {stage} / {total}`
end

-- The skip-stage product's action. Refuses at the finish so a purchase never does nothing.
function Rules.skip(data: any, total: number): boolean
	return Rules.reach(data, (data.stage or 1) + 1, total)
end

return Rules
