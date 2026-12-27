--!strict
-- ComboChit (#1203, part of #1175): the combo meter's paper art. A cream tag pinned a little
-- crooked beside Train holds the word and a round disc that wears the combo's heat (sky to
-- gold) with the multiplier in chalk display type on a bold ink rim. paint() fills it from the
-- server's combo; pose() puts it back on its pin. Built once; the controller animates it.
--
--   local art = ComboChit.new(env, { theme = Tokens, rules = ComboMeter, max = 21, phone = true })
--   art.root.Parent = gui; art.paint(7); art.pose()
local ComboChit = {}

ComboChit.REST = -4 -- degrees: the tag hangs crooked, like a pinned paper tag
ComboChit.WIDE = 1.4 -- the disc's width over its height
ComboChit.TALL = 56 -- px at UIScale 1: the most a big screen's slot grows the chit

export type Env = { rbx: any } -- Instance/UDim2/UDim/Vector2/Color3/Font/Enum
export type Opts = { theme: any, rules: any, max: number, phone: boolean?, tokens: any? }

function ComboChit.new(env: Env, o: Opts)
	local rbx, Theme, rules = env.rbx, o.theme, o.rules
	local UDim2, t = rbx.UDim2, o.tokens or o.theme.base
	local function hex(colour: string): any
		return rbx.Color3.fromHex(colour)
	end
	local function new(class: string, parent: any, props: { [string]: any }): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function text(parent: any, role: string, colour: string, order: number): any
		return new("TextLabel", parent, {
			BackgroundTransparency = 1,
			AutomaticSize = rbx.Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			FontFace = Theme.font(role, rbx.Font, rbx.Enum),
			TextSize = Theme.size(role, o.phone),
			TextColor3 = hex(colour),
			LayoutOrder = order,
		})
	end
	local home = UDim2.fromScale(1, 0.5) -- device-check: ignore (hugs Train's side of the slot)
	local root =
		new("Frame", nil, { Name = "ComboMeter", BackgroundTransparency = 1, Visible = false })
	new("UISizeConstraint", root, { MaxSize = rbx.Vector2.new(math.huge, ComboChit.TALL) })
	local chit = new("Frame", root, { -- the paper tag, as wide as its word and disc
		Name = "Chit",
		AnchorPoint = rbx.Vector2.new(1, 0.5),
		Position = home,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = rbx.Enum.AutomaticSize.X,
		BackgroundColor3 = hex(t.paper),
		Rotation = ComboChit.REST,
	})
	local gap = rbx.UDim.new(0, Theme.radius.small)
	new("UICorner", chit, { CornerRadius = gap })
	new("UIStroke", chit, { Color = hex(t.ink), Thickness = Theme.stroke.regular })
	new("UIPadding", chit, { PaddingLeft = gap })
	new("UIListLayout", chit, {
		FillDirection = rbx.Enum.FillDirection.Horizontal,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
		Padding = gap,
	})
	local word = text(chit, "label", Theme.textOn(t, "paper"), 1)
	word.Text = rules.TEXT.label
	local disc = new("Frame", chit, {
		Name = "Disc",
		Size = UDim2.fromScale(ComboChit.WIDE, 1), -- a capsule, so "x21" fits a phone's slot
		SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = hex(rules.heat(t, 1, o.max)),
		LayoutOrder = 2,
	})
	new("UICorner", disc, { CornerRadius = rbx.UDim.new(0.5, 0) })
	new("UIStroke", disc, { Color = hex(t.ink), Thickness = Theme.stroke.bold })
	local times = text(disc, "number", t.chalk, 1)
	times.TextSize = Theme.size("label", o.phone) -- a phone's slot is ~22 px tall
	times.AutomaticSize, times.Size = rbx.Enum.AutomaticSize.None, UDim2.fromScale(1, 1)
	new("UIStroke", times, { Color = hex(t.ink), Thickness = Theme.stroke.regular })

	local art = { root = root, chit = chit, disc = disc, times = times, home = home }
	-- The multiplier and the disc's heat for the server's `combo`.
	function art.paint(combo: number?)
		times.Text = rules.text(combo)
		disc.BackgroundColor3 = hex(rules.heat(t, combo, o.max))
	end
	-- Back on its pin: crooked at rest, in its place, at full size.
	function art.pose()
		chit.Rotation, chit.Position = ComboChit.REST, home
		local scale = disc:FindFirstChild("MotionScale")
		if scale then
			scale.Scale = 1
		end
	end
	return art
end

return table.freeze(ComboChit)
