--!strict
-- FxPool (#1132, the #1131 UI contract): pooled effect instances with the low-end phone budget
-- enforced in ONE place, so no lane can overshoot it. Juice is optional and client-only: a
-- refused lease or a gated burst never changes what the server granted.
--
--   local fx = env.fx                                  -- built once in init.client.luau
--   fx.particles(emitter, 12)                          -- emits at most 8; 0 when gated
--   local hl = fx.lease("highlight"); if hl then hl.Adornee = chest end
--   fx.release(hl)                                     -- back to the pool for the next one
--   local vp = fx.lease("viewport")                    -- the ONE live ViewportFrame, or nil
--
-- Budget (FxPool.BUDGET): <= 8 coins and <= 8 particles a burst, 1 live ViewportFrame,
-- <= 5 Highlights and <= 2 CanvasGroups alive at once.

local FxPool = {}

FxPool.BUDGET =
	table.freeze({ coins = 8, particles = 8, viewport = 1, highlight = 5, canvasGroup = 2 })

local CLASS = table.freeze({
	viewport = "ViewportFrame",
	highlight = "Highlight",
	canvasGroup = "CanvasGroup",
	image = "ImageLabel",
})

export type Kind = "viewport" | "highlight" | "canvasGroup" | "image"
export type Env = {
	Instance: any,
	motion: any, -- client/ui/Motion: the reduced-motion / Lite gate
}

function FxPool.new(env: Env)
	local fx = {}
	local free: { [string]: { any } } = {}
	local live: { [string]: number } = {}
	local kindOf: { [any]: string } = {} -- leased instance -> kind

	-- A pooled instance of `kind`, or nil when its budget is spent. Parent it yourself.
	function fx.lease(kind: Kind): any?
		local class = assert(CLASS[kind], `FxPool: no kind {kind}`)
		local cap = (FxPool.BUDGET :: any)[kind]
		if cap and (live[kind] or 0) >= cap then
			return nil
		end
		local pool = free[kind] or {}
		free[kind] = pool
		local inst = table.remove(pool) or env.Instance.new(class)
		live[kind] = (live[kind] or 0) + 1
		kindOf[inst] = kind
		return inst
	end

	-- Unparent a leased instance and keep it for the next lease. Unknown instances are ignored.
	function fx.release(inst: any)
		local kind = kindOf[inst]
		if not kind then
			return
		end
		kindOf[inst] = nil
		live[kind] -= 1
		if kind == "highlight" then
			inst.Adornee = nil
		end
		inst.Parent = nil
		table.insert(free[kind], inst)
	end

	function fx.live(kind: Kind): number
		return live[kind] or 0
	end

	-- A one-shot burst of at most BUDGET.particles; none under reduced motion or Lite.
	function fx.particles(emitter: any, count: number): number
		local n = if env.motion.enabled()
			then math.clamp(math.floor(count), 0, FxPool.BUDGET.particles)
			else 0
		if n > 0 then
			emitter:Emit(n)
		end
		return n
	end

	return fx
end

return table.freeze(FxPool)
