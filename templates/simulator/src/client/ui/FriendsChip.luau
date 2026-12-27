--!strict
-- FriendsChip (#1212): the friends-in-server boost as a paper chip beside Train. The friends
-- medallion, then "+20% 2/3" (shared/FriendParty, from the server's "Friends" attribute: what
-- FriendBonus pays). The rim turns gold at the cap. A counted friend joining flies paper
-- confetti into the medallion. Display only: no reward is decided here.
--
--   require(script.ui.FriendsChip).mount({ env = env, theme = SimTheme, icons = Icons,
--   	iconArt = IconArt, rules = FriendParty, spec = Config.social.friendBonus, player = player,
--   	parent = gui,
--   	place = function(f) Fit.apply(f, Slots.friend) end, phone = Device.read().smallScreen })

local FriendsChip = {}

FriendsChip.CONFETTI = 6 -- paper discs a friend joining flies in (FxPool caps at 8)

export type Options = {
	env: any, -- init.client's env: rbx, motion, fx
	theme: any, -- shared/Theme (tokens, font, size, stroke, radius)
	icons: any, -- shared/Icons
	iconArt: any, -- client/ui/IconArt
	rules: any, -- shared/FriendParty
	spec: any, -- Config.social.friendBonus
	player: any,
	parent: any,
	place: (any) -> (), -- Fit.apply at Slots.friend
	phone: boolean?,
}

function FriendsChip.mount(o: Options)
	local env, theme, rules = o.env, o.theme, o.rules
	local r, motion = env.rbx, env.motion
	local UDim2, Vector2, tokens = r.UDim2, r.Vector2, theme.base
	local conns: { any } = {}
	local function hex(token: string): any
		return r.Color3.fromHex(tokens[token])
	end
	local function inst(class: string, props: { [string]: any }, parent: any): any
		local x = r.Instance.new(class)
		for k, v in props do
			x[k] = v
		end
		x.Parent = parent
		return x
	end
	local function paper(frame: any, face: string, rim: string): any
		frame.BackgroundColor3, frame.BorderSizePixel = hex(face), 0
		inst("UICorner", { CornerRadius = r.UDim.new(0, theme.radius.small) }, frame)
		return inst("UIStroke", {
			ApplyStrokeMode = r.Enum.ApplyStrokeMode.Border,
			Color = hex(rim),
			Thickness = theme.stroke.regular,
		}, frame)
	end
	local function text(parent: any, role: string, surface: string): any
		local label = inst("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = r.Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			FontFace = theme.font(role, r.Font, r.Enum),
			TextSize = theme.size(role, o.phone),
			TextColor3 = r.Color3.fromHex(theme.textOn(tokens, surface)), -- readable on its face
		}, parent)
		inst("UITextSizeConstraint", { MinTextSize = theme.size(role, true) }, label)
		return label
	end
	local function row(parent: any)
		inst("UIListLayout", {
			FillDirection = r.Enum.FillDirection.Horizontal,
			VerticalAlignment = r.Enum.VerticalAlignment.Center,
			SortOrder = r.Enum.SortOrder.LayoutOrder,
			Padding = r.UDim.new(0.03, 0),
		}, parent)
	end
	local function medallion(name: string, parent: any, height: number, order: number): any
		local icon = o.iconArt.new({ rbx = r, motion = motion, theme = theme }, o.icons.ART[name])
		-- Square on the row's height (RelativeYY): no Scale width for an AutomaticSize row.
		icon.frame.SizeConstraint = r.Enum.SizeConstraint.RelativeYY
		icon.frame.Size, icon.frame.LayoutOrder = UDim2.fromScale(height, height), order
		icon.frame.Parent = parent
		return icon
	end

	local wrap = inst("Frame", { Name = "FriendsChip", BackgroundTransparency = 1 }, nil)
	o.place(wrap)
	inst("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, wrap) -- the touch floor
	local body = inst("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, wrap)
	local sheet = inst("Frame", { Size = UDim2.fromScale(1, 1) }, body)
	sheet.Position = UDim2.fromScale(0, 0.1) -- device-check: ignore (the under-sheet's drop)
	paper(sheet, "kraft", "ink") -- the darker sheet under the chip: cut card lifted off the HUD
	local chip = inst(
		"TextButton",
		{ Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1) },
		body
	)
	local rim = paper(chip, "paper", "ink")
	inst("UIGradient", { -- top-lit fibre, a multiply so the paper token keeps its hue
		Rotation = 90,
		Color = r.ColorSequence.new(
			hex("chalk"),
			r.Color3.fromHex(theme.mix(tokens.chalk, tokens.ink, 0.12))
		),
	}, chip)
	inst(
		"UIPadding",
		{ PaddingLeft = r.UDim.new(0.04, 0), PaddingRight = r.UDim.new(0.04, 0) },
		chip
	)
	row(chip)
	local friends = medallion("friends", chip, 0.84, 1)
	local label = text(chip, "number", "paper")
	label.LayoutOrder = 2
	wrap.Parent = o.parent
	table.insert(conns, motion.press(chip, body))

	local last: any = nil
	local function refresh()
		local view = rules.view(o.spec, o.player:GetAttribute("Friends"))
		label.Text = view.text
		rim.Color = hex(if view.full then "premium" else "ink")
		rim.Thickness = if view.full then theme.stroke.bold else theme.stroke.regular
		local change = rules.change(last, view)
		last = view
		if change == "up" then
			motion.scale(body, "pulse")
			local fx = env.fx
			fx.coins(fx.centre(chip), fx.centre(friends.frame), {
				count = FriendsChip.CONFETTI,
				disc = tokens.premium,
				done = friends.bump,
			})
		elseif change == "down" then
			friends.wobble()
		end
	end
	table.insert(conns, o.player:GetAttributeChangedSignal("Friends"):Connect(refresh))
	refresh()

	return {
		frame = wrap,
		destroy = function()
			for _, c in conns do
				if type(c) == "function" then
					c()
				else
					c:Disconnect()
				end
			end
			wrap:Destroy()
		end,
	}
end

return table.freeze(FriendsChip)
