--!strict
-- ActionGlow (#1206): Rebirth's tile in the action stack fills and glows. A gold strip along the
-- tile's foot fills toward the rebirth cost (shared/ActionStack.rebirth). Once the balance covers
-- it, the rim turns bold gold, the medallion bumps, and a gold halo behind the tile breathes in
-- and out on Motion's "rise" timing. Each breath is one tween, then a delay for the next, never
-- per-frame work. The chain stops when Rebirth is spent or motion is gated, and under reduced
-- motion the halo holds lit. Display only: the server decides the rebirth.
--
--   local glow = ActionGlow.attach(deps, rebirthTile)
--   glow.set(ActionStack.rebirth(cost, balance))

local ActionGlow = {}

ActionGlow.HALO = 0.14 -- the halo's spill past the tile, in the tile's Scale
ActionGlow.BREATH = table.freeze({ 0.25, 0.65 }) -- the halo's transparency, breathed in and out

export type Deps = {
	rbx: any,
	motion: any, -- env.motion: enabled, tween
	theme: any, -- shared/Theme
	delay: (number, (...any) -> (), ...any) -> any, -- task.delay
	beat: number, -- Motion.PRESET.rise.time: one breath in or out
}

function ActionGlow.attach(d: Deps, tile: any): any
	local r, theme, motion = d.rbx, d.theme, d.motion
	local UDim2 = r.UDim2
	local function hex(token: string): any
		return r.Color3.fromHex(theme.base[token])
	end
	local function inst(class: string, props: { [string]: any }, parent: any): any
		local x = r.Instance.new(class)
		for k, v in props do
			x[k] = v
		end
		x.Parent = parent
		return x
	end
	local function round(parent: any, full: boolean?)
		local radius = if full then r.UDim.new(1, 0) else r.UDim.new(0, theme.radius.large)
		inst("UICorner", { CornerRadius = radius }, parent)
	end
	local halo = inst("Frame", {
		Name = "Halo",
		AnchorPoint = r.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (centred behind the tile)
		Size = UDim2.fromScale(1 + ActionGlow.HALO, 1 + ActionGlow.HALO * 2),
		BackgroundColor3 = hex("premium"),
		BackgroundTransparency = 1,
		ZIndex = 0, -- behind the kraft shadow and the face
	}, tile.wrap)
	round(halo)
	local strip = inst("Frame", {
		Name = "Strip",
		AnchorPoint = r.Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.97), -- device-check: ignore (along the tile's foot)
		Size = UDim2.fromScale(0.8, 0.06),
		BackgroundColor3 = hex("kraft"),
	}, tile.face)
	round(strip, true)
	local fill = inst("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = hex("premium"),
	}, strip)
	round(fill, true)

	local glowing, breath = false, 0
	local function breathe(mine: number, out: boolean)
		if mine ~= breath or not glowing or not motion.enabled() then
			return
		end
		local goal = ActionGlow.BREATH[if out then 2 else 1]
		motion.tween(halo, "rise", { BackgroundTransparency = goal })
		d.delay(d.beat, breathe, mine, not out)
	end
	local glow = { halo = halo, fill = fill }
	function glow.set(ready: boolean, progress: number)
		motion.tween(fill, "fade", { Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1) })
		if ready == glowing then
			return
		end
		glowing, breath = ready, breath + 1
		tile.rim.Color = hex(if ready then "premium" else "ink")
		tile.rim.Thickness = if ready then theme.stroke.bold else theme.stroke.regular
		halo.BackgroundTransparency = if ready then ActionGlow.BREATH[1] else 1
		if ready then
			tile.icon.bump()
			breathe(breath, true)
		end
	end
	return glow
end

return table.freeze(ActionGlow)
