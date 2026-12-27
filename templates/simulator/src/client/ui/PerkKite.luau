--!strict
-- PerkKite (#1179): one perk as a paper kite diamond (cross spar, level on its face, name
-- under it) in a 44 pt+ hit box. paint(detail, selected) reads PerkTree.detail: faded kraft
-- locked, paper open, the accent when affordable, gold maxed. burst() pulses it and scatters
-- pooled paper chips once the server grants a level; nothing runs under reduced motion.
--
--   local kite = PerkKite.new(env, node, column)   -- column: the tree's column width, px
--   kite.hit.Parent = strip                        -- the caller positions the hit box
--   kite.paint(PerkTree.detail(...), selected)

local PerkKite = {}

PerkKite.SIZE = 56 -- the hit box's width, px; the diamond sits square in its top
PerkKite.NAME = 32 -- two lines of the name under it, px
PerkKite.CHIPS = 8 -- paper chips a granted level bursts (FxPool.BUDGET.particles)

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Font/Enum
	theme: any, -- ReplicatedStorage.Simulator.Theme
	motion: any, -- env.motion: the pulse and the chips' scatter, gated by reduced motion
	fx: any, -- env.fx: chips are pooled "image" leases
	phone: boolean?,
}

function PerkKite.new(env: Env, node: any, column: number)
	local rbx, Theme = env.rbx, env.theme
	local UDim2, Vector2, tokens, hex = rbx.UDim2, rbx.Vector2, Theme.base, rbx.Color3.fromHex
	local N = PerkKite.SIZE
	local function make(class: string, props: { [string]: any }, parent: any?): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local function text(role: string, props: { [string]: any }, parent: any): any
		props.BackgroundTransparency, props.TextWrapped, props.ZIndex = 1, true, 3
		props.FontFace = Theme.font(role, rbx.Font, rbx.Enum)
		props.TextSize = Theme.size(role, env.phone)
		return make("TextLabel", props, parent)
	end
	local hit = make("TextButton", {
		Text = "",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(0, N, 0, N + PerkKite.NAME), -- device-check: ignore (a kite's hit box)
		ZIndex = 2,
	})
	make("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, hit)
	local visual = make("Frame", {
		Name = "Kite",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(0.62, 0.62), -- the diamond, square on the box's width
		SizeConstraint = rbx.Enum.SizeConstraint.RelativeXX,
		Position = UDim2.new(0.5, 0, 0, N / 2), -- device-check: ignore (inside its hit box)
		Rotation = 45,
		ZIndex = 2,
	}, hit)
	make("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small / 2) }, visual)
	make("Frame", { -- the kite's cross spar
		Size = UDim2.new(1, 0, 0, 2),
		Position = UDim2.fromScale(0, 0.5), -- device-check: ignore (inside the diamond)
		BackgroundColor3 = hex(tokens.ink),
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, visual)
	local stroke = make("UIStroke", { ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border }, visual)
	local level = text("number", { Name = "Level", Size = UDim2.new(1, 0, 0, N) }, hit)
	text("label", {
		Name = "Label",
		Size = UDim2.new(0, column - 8, 0, PerkKite.NAME), -- device-check: ignore (one column)
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1), -- device-check: ignore (under the kite)
		TextYAlignment = rbx.Enum.TextYAlignment.Top,
		Text = node.name,
		TextColor3 = hex(tokens.ink),
	}, hit)

	local kite = { hit = hit, visual = visual }
	function kite.paint(detail: any, selected: boolean)
		local surface = if detail.state == "locked"
			then "kraft"
			elseif detail.canBuy then "accent"
			elseif detail.state == "maxed" then "premium"
			else "paper"
		visual.BackgroundColor3 = hex((tokens :: any)[surface])
		visual.BackgroundTransparency = if detail.state == "locked" then 0.3 else 0
		stroke.Color = hex(if selected then tokens.skyDeep else tokens.ink)
		stroke.Thickness = if selected then Theme.stroke.bold else Theme.stroke.regular
		level.Text, level.TextColor3 = detail.level, hex(Theme.textOn(tokens, surface))
	end
	function kite.burst()
		env.motion.scale(visual, "pulse")
		for i = 1, if env.motion.enabled() then PerkKite.CHIPS else 0 do
			local chip = env.fx.lease("image")
			if not chip then
				return
			end
			chip.Image, chip.Rotation, chip.BorderSizePixel, chip.ZIndex = "", 45, 0, 4
			chip.AnchorPoint, chip.BackgroundTransparency = Vector2.new(0.5, 0.5), 0
			chip.BackgroundColor3 = hex(if i % 2 == 0 then tokens.accent else tokens.premium)
			chip.Size, chip.Position = UDim2.fromOffset(9, 9), UDim2.new(0.5, 0, 0, N / 2) -- device-check: ignore (a chip, from the diamond)
			chip.Parent = hit
			local a, r = 2 * math.pi * i / PerkKite.CHIPS, N * 0.8
			local out = UDim2.new(0.5, math.cos(a) * r, 0, N / 2 + math.sin(a) * r) -- device-check: ignore (a chip's flight)
			local function done()
				chip.Rotation = 0 -- the pool's next lease (a coin) expects a plain image
				env.fx.release(chip)
			end
			local tween =
				env.motion.tween(chip, "scatter", { Position = out, BackgroundTransparency = 1 })
			if tween then
				tween.Completed:Once(done)
			else
				done()
			end
		end
	end
	return kite
end

return PerkKite
