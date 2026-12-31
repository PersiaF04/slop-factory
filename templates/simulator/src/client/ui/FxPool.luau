--!strict
-- FxPool (#1132, the #1131 UI contract): pooled effect instances with the low-end phone budget
-- enforced in ONE place, so no lane can overshoot it. Juice is optional and client-only: a
-- refused lease or a gated burst never changes what the server granted.
--
--   local fx = env.fx                                  -- built once in init.client.luau
--   fx.particles(emitter, 12)                          -- emits at most 8; 0 when gated
--   local hl = fx.lease("highlight"); if hl then hl.Adornee = chest end
--   fx.release(hl)                                     -- back to the pool for the next one
--   local vp = fx.lease("viewport")                    -- the ONE moving preview ViewportFrame, or nil
--   fx.coins(fx.centre(chest), fx.centre(counter), { count = 6, image = icon, done = bump })
--   fx.coins(from, to, { count = 6, disc = Tokens.base.premium })  -- paper diamonds, no image
--   fx.pop(kite.PrimaryPart, Text.format(...))          -- a rising "+N" over a part
--
-- Budget (FxPool.BUDGET): <= 8 coins and <= 8 particles a burst (scaled by env.budget's rate), 1 moving preview ViewportFrame, at most 20 still critter portraits,
-- <= 5 Highlights and <= 2 CanvasGroups alive at once, <= 8 pops rising at once.

local FxPool = {}

FxPool.BUDGET = table.freeze({
	coins = 8,
	particles = 8,
	viewport = 1,
	critterViewport = 20, -- static Index portraits; the one moving preview stays "viewport"
	highlight = 5,
	canvasGroup = 2,
	pop = 8,
})

local CLASS = table.freeze({
	viewport = "ViewportFrame",
	critterViewport = "ViewportFrame",
	highlight = "Highlight",
	canvasGroup = "CanvasGroup",
	image = "ImageLabel",
	label = "TextLabel", -- a 2D pop on the FX layer (#1137)
	value = "NumberValue", -- a coin's arc clock (#1138)
	pop = "BillboardGui",
})

export type Kind =
	"viewport"
	| "critterViewport"
	| "highlight"
	| "canvasGroup"
	| "image"
	| "label"
	| "pop"
	| "value"

export type Env = {
	Instance: any,
	motion: any, -- client/ui/Motion: the reduced-motion / Lite gate
	-- Needed by coins and pops only:
	rbx: { UDim2: any, Vector2: any, Vector3: any, Color3: any, Enum: any, Font: any }?,
	theme: any?, -- shared/Theme
	layer: (() -> any)?, -- the 2D FX parent (a ScreenGui); coins fly in its coordinates
	billboards: any?, -- where pops live (PlayerGui)
	budget: (() -> { rate: number })?, -- Effects.budget by graphics level (#1569): burst scale
	delay: ((number, () -> ()) -> ())?, -- task.delay
}

-- Call `fn` when `tween` completes, or now when Motion gated it (nil).
local function after(tween: any?, fn: () -> ())
	if tween then
		tween.Completed:Once(fn)
	else
		fn()
	end
end

function FxPool.new(env: Env)
	local fx = {}
	local free: { [string]: { any } } = {}
	local live: { [string]: number } = {}
	local kindOf: { [any]: string } = {} -- leased instance -> kind

	-- A pooled instance of `kind`, or nil when its budget is spent. Parent it yourself.
	-- Under Lite (#1569) highlights stay in the pool: the outline is decoration then, and
	-- callers take nil as the capped case. Reduced motion alone keeps them — they mark
	-- claimable chests and rare critters, legibility rather than flair.
	function fx.lease(kind: Kind): any?
		local class = assert(CLASS[kind], `FxPool: no kind {kind}`)
		if kind == "highlight" and env.motion.lite() then
			return nil
		end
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

	-- True on Effects: Lite only, so a module without a Motion handle (DefenceFx's pooled
	-- volley Beams) can drop its juice under the same gate that withholds highlights.
	fx.lite = env.motion.lite

	-- A one-shot burst of at most BUDGET.particles; none under reduced motion or Lite.
	function fx.particles(emitter: any, count: number): number
		local n = if env.motion.enabled()
			then math.clamp(math.floor(count), 0, FxPool.BUDGET.particles)
			else 0
		if n > 0 and env.budget then -- a lower graphics level bursts fewer, never none
			n = math.max(1, math.floor(n * env.budget().rate + 0.5))
		end
		if n > 0 then
			emitter:Emit(n)
		end
		return n
	end

	-- The screen centre of a GuiObject, for coins' from and to.
	function fx.centre(gui: any): any
		return gui.AbsolutePosition + gui.AbsoluteSize / 2
	end

	-- 1..BUDGET.coins pooled coins scatter from `from` and arc into `to` (screen px), `gap`
	-- seconds apart (30 ms by default). Gated: no coins, `done` at once, so the counter just
	-- updates. Returns coins flown.
	function fx.coins(
		from: any,
		to: any,
		o: {
			count: number,
			image: string?,
			disc: string?,
			gap: number?,
			done: (() -> ())?,
		}
	): number
		local r, layer, delay = env.rbx :: any, (env.layer :: any)(), env.delay :: any
		local n = if env.motion.enabled()
			then math.clamp(math.floor(o.count), 0, FxPool.BUDGET.coins)
			else 0
		local landed = 0
		local function at(p: any)
			local q = p - layer.AbsolutePosition
			return r.UDim2.fromOffset(q.X, q.Y) -- device-check: ignore (a coin's flight point, not HUD layout)
		end
		for i = 1, n do
			local coin = assert(fx.lease("image"), "FxPool: image has no cap")
			coin.Image, coin.BackgroundTransparency, coin.AnchorPoint =
				o.image or "", if o.disc then 0 else 1, r.Vector2.new(0.5, 0.5)
			-- `disc` (#1176): no image, a paper-confetti diamond of that colour with an ink edge.
			local edge = coin:FindFirstChild("Edge")
			if o.disc and not edge then
				edge = env.Instance.new("UIStroke")
				edge.Name, edge.Parent = "Edge", coin
			end
			if edge then
				edge.Enabled = o.disc ~= nil
			end
			if o.disc then
				coin.BackgroundColor3 = r.Color3.fromHex(o.disc)
				edge.Color, edge.Thickness =
					r.Color3.fromHex(env.theme.base.ink), env.theme.stroke.regular
			end
			coin.Rotation = if o.disc then 45 else 0
			coin.Size = r.UDim2.fromScale(0.07, 0.07) -- device-check: ignore (a decorative coin, not HUD layout)
			coin.SizeConstraint = r.Enum.SizeConstraint.RelativeYY -- a square 7% of the screen height
			coin.Position, coin.ZIndex, coin.Parent = at(from), 10, layer
			local a = 2 * math.pi * i / n
			local out = from + r.Vector2.new(math.cos(a), math.sin(a)) * 48
			-- The arc (#1138): a quadratic curve from `out` to `to`, its control point a third of
			-- the flight off to one side (alternate coins swap sides), eased on `fly` (Quad In).
			local d = to - out
			local bow = (out + to) / 2 + r.Vector2.new(-d.Y, d.X) * ((i % 2 * 2 - 1) / 3)
			delay((i - 1) * (o.gap or 0.03), function()
				after(env.motion.tween(coin, "scatter", { Position = at(out) }), function()
					local clock = assert(fx.lease("value"), "FxPool: value has no cap")
					clock.Value = 0
					local step = clock.Changed:Connect(function(x: number)
						local u = 1 - x
						coin.Position = at(out * (u * u) + bow * (2 * u * x) + to * (x * x))
					end)
					after(env.motion.tween(clock, "fly", { Value = 1 }), function()
						step:Disconnect()
						fx.release(clock)
						coin.Position = at(to)
						fx.release(coin)
						landed += 1
						if landed == n and o.done then
							o.done()
						end
					end)
				end)
			end)
		end
		if n == 0 and o.done then
			o.done()
		end
		return n
	end

	-- A pooled outlined number rising over `adornee` and fading; nil when gated or 8 are up.
	-- `text` comes from the caller (a string table or Text.format), never a literal here.
	function fx.pop(adornee: any, text: string): any?
		local r, theme = env.rbx :: any, env.theme :: any
		local bb = env.motion.enabled() and fx.lease("pop")
		if not bb then
			return nil
		end
		local label = bb:FindFirstChild("Label")
		if not label then
			-- Screen px and unlit, so the number reads the same at any distance.
			bb.Size = r.UDim2.fromOffset(160, 40) -- device-check: ignore (world UI: a BillboardGui)
			bb.AlwaysOnTop, bb.LightInfluence = true, 0
			label = env.Instance.new("TextLabel")
			label.Name, label.BackgroundTransparency = "Label", 1
			label.Size = r.UDim2.fromScale(1, 1) -- fills its BillboardGui
			label.FontFace, label.TextSize =
				theme.font("number", r.Font, r.Enum), theme.size("number")
			label.TextColor3 = r.Color3.fromHex(theme.base.chalk)
			local stroke = env.Instance.new("UIStroke")
			stroke.Color, stroke.Thickness = r.Color3.fromHex(theme.base.ink), theme.stroke.regular
			stroke.Parent, label.Parent = label, bb
		end
		label.Text, label.TextTransparency = text, 0
		bb.Adornee, bb.StudsOffsetWorldSpace, bb.Parent =
			adornee, r.Vector3.new(0, 2, 0), env.billboards
		env.motion.tween(label, "rise", { TextTransparency = 1 })
		after(
			env.motion.tween(bb, "rise", { StudsOffsetWorldSpace = r.Vector3.new(0, 4, 0) }),
			function()
				fx.release(bb)
			end
		)
		return bb
	end

	return fx
end

return table.freeze(FxPool)
