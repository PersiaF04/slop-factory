--!strict
-- Counter (#1135, the #1131 UI contract): a currency read-out — a paper-cut icon and a big
-- rounded number with a thick ink UIStroke, no pill or panel behind either. Fixed TextSize
-- per breakpoint (never TextScaled); the row sizes itself with AutomaticSize. Count-up runs
-- on env.motion's spring and snaps to the value when motion is gated, so the number the
-- server granted is always what settles on screen.
--
--   local counter = Counter.new(env, { currency = "Breeze" })   -- env.icon draws its medallion
--   counter.frame.Parent = layers.get("HUD")     -- the caller sizes the frame from its slot
--   counter.set(have("Breeze"))                  -- snap
--   counter.set(have("Breeze"), true)            -- count up, pulse when it lands
--   local at = counter.anchor()                  -- pill centre for FX-layer coin landings

local Counter = {}

-- The icon's side as a multiple of the number's TextSize: one text line tall, so it reads
-- beside the digits without growing the row past the old glyph (a 390 px landscape phone).
Counter.ICON = 1.2

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Font/Enum
	motion: any, -- env.motion: spring + scale; a spec passes a fake whose enabled() is false
	theme: any, -- ReplicatedStorage.Simulator.Theme (tokens, font, size, stroke)
	abbreviate: (number) -> string, -- Rules.abbreviate (up to decillions)
	phone: boolean?, -- phone breakpoint: Theme's smaller `number` size
	tokens: any?, -- Theme tokens; theme.base by default
	icon: ((currency: string) -> any)?, -- builds the #1194 IconArt medallion for a currency
}

export type Counter = {
	frame: any,
	set: (value: number, countUp: boolean?) -> (),
	anchor: () -> any, -- Vector2, the read-out's centre in AbsolutePosition space
}

function Counter.new(env: Env, opts: { currency: string }): Counter
	local rbx = env.rbx
	local Theme = env.theme
	local tokens = env.tokens or Theme.base

	local frame = rbx.Instance.new("Frame")
	frame.Name = `{opts.currency}Counter`
	frame.BackgroundTransparency = 1
	local row = rbx.Instance.new("UIListLayout")
	row.FillDirection = rbx.Enum.FillDirection.Horizontal
	row.HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center
	row.VerticalAlignment = rbx.Enum.VerticalAlignment.Center
	row.Padding = rbx.UDim.new(0, 6)
	row.SortOrder = rbx.Enum.SortOrder.LayoutOrder
	row.Parent = frame

	local size = Theme.size("number", env.phone)
	local function glyph(name: string, text: string, order: number): any
		local label = rbx.Instance.new("TextLabel")
		label.Name, label.LayoutOrder = name, order
		label.AutomaticSize = rbx.Enum.AutomaticSize.XY
		label.BackgroundTransparency = 1
		label.FontFace = Theme.font("number", rbx.Font, rbx.Enum)
		label.TextSize = size
		label.TextColor3 = rbx.Color3.fromHex(tokens.chalk)
		label.Text = text
		local stroke = rbx.Instance.new("UIStroke")
		stroke.ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Contextual
		stroke.Color = rbx.Color3.fromHex(tokens.ink)
		stroke.Thickness = Theme.stroke.bold
		stroke.Parent = label
		label.Parent = frame
		return label
	end
	local icon = env.icon and env.icon(opts.currency)
	if icon then
		icon.frame.Name, icon.frame.LayoutOrder = "Icon", 1
		local side = math.round(size * Counter.ICON)
		icon.frame.Size = rbx.UDim2.fromOffset(side, side) -- device-check: ignore (in the row)
		icon.frame.Parent = frame
	end
	local number = glyph("Number", env.abbreviate(0), 2)

	-- Retargetable spring on the shown fraction: each server update moves the goal, and a
	-- gated set() snaps straight to the granted value. `last` is the last rendered number,
	-- so a retarget mid-climb keeps counting up instead of regressing.
	local last, base, target = 0, 0, 0
	local spring = env.motion.spring(0, function(x: number)
		last = math.floor(base + (target - base) * x + 0.5)
		number.Text = env.abbreviate(last)
	end)

	local counter = { frame = frame }
	function counter.set(value: number, countUp: boolean?)
		if countUp and last ~= value then
			base, target = last, value
			spring.set(1)
			env.motion.scale(frame, "pulse")
			if icon then
				icon.wobble()
			end
			return
		end
		base, target = value, value
		spring.snap(1)
	end
	function counter.anchor(): any
		local p, s = frame.AbsolutePosition, frame.AbsoluteSize
		return rbx.Vector2.new(p.X + s.X / 2, p.Y + s.Y / 2)
	end
	return table.freeze(counter :: any) :: Counter
end

return table.freeze(Counter)
