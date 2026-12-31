--!strict
-- Styled HUD primitives (#778): every game builds buttons, pills and panels from a Theme
-- instead of hand-rolled Frames, so the whole factory shares one look — chunky rounded
-- gradient buttons with a dark stroke (no drop shadow), pill counters, card panels.
-- `env` carries { rbx = the roblox stdlib, theme = Theme.fromSpec(...), tweens = TweenService
-- or nil in specs, on = (node, event, fn) or nil to Connect the real signal, reducedMotion =
-- () -> the player's Accessibility setting, or nil }. Lune has no
-- GUI events, so specs pass `on` to record and fire them. Press 0.94 + spring back, hover grow.

local Theme = require("./Theme")

export type Env = {
	rbx: any,
	theme: Theme.Theme,
	tweens: any?,
	on: ((any, string, any) -> ())?,
	reducedMotion: (() -> boolean)?,
}

local Ui = {}

-- Seconds a pill's count takes to roll to a new number: quick enough that a burst of
-- earnings never lags behind, long enough to read as a count-up.
Ui.COUNT_SECONDS = 0.4
-- A panel opening slides up this far into place, over this long, overshooting a little
-- (Back easing) so it lands with a slight bounce.
Ui.OPEN_SLIDE = 24
Ui.OPEN_SECONDS = 0.3

local function on(env: Env, node: any, event: string, fn: any)
	if env.on then
		env.on(node, event, fn)
	else
		node[event]:Connect(fn)
	end
end

-- Motion plays only with TweenService and while the player's Accessibility `reducedMotion`
-- is off (read at each animation, so the setting applies the moment it syncs); else snap.
local function animates(env: Env): boolean
	return env.tweens ~= nil and not (env.reducedMotion and env.reducedMotion())
end

local function color(env: Env, hex: string): any
	return env.rbx.Color3.fromHex(hex)
end

-- Rounded gradient fill with the dark outline; `fill` lightens toward the top.
local function face(env: Env, node: any, fill: string, radius: number)
	local rbx, theme = env.rbx, env.theme
	node.BackgroundColor3 = color(env, fill)
	node.BorderSizePixel = 0
	local corner = rbx.Instance.new("UICorner")
	corner.CornerRadius = rbx.UDim.new(0, radius)
	corner.Parent = node
	-- The lighter top. A UIGradient also tints a node's text, so on labels and buttons it runs
	-- white to light grey over a lifted fill: white text stays near white.
	local grad = rbx.Instance.new("UIGradient")
	grad.Rotation = 90
	if node.ClassName == "TextButton" or node.ClassName == "TextLabel" then
		node.BackgroundColor3 = color(env, Theme.lift(fill, 0.12))
		grad.Color = rbx.ColorSequence.new({
			rbx.ColorSequenceKeypoint.new(0, rbx.Color3.new(1, 1, 1)),
			rbx.ColorSequenceKeypoint.new(1, rbx.Color3.new(0.86, 0.86, 0.86)),
		})
	else
		grad.Color = rbx.ColorSequence.new({
			rbx.ColorSequenceKeypoint.new(0, color(env, Theme.lift(fill, 0.22))),
			rbx.ColorSequenceKeypoint.new(1, color(env, fill)),
		})
	end
	grad.Parent = node
	local stroke = rbx.Instance.new("UIStroke")
	stroke.Thickness, stroke.Color = theme.stroke, color(env, theme.outline)
	stroke.ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border
	stroke.Parent = node
end

-- The thin ink edge on white text (#1562): 1.5 px, or 1 px under 18 px so it never swamps
-- the letters. A thick text stroke reads as the black blob Persia asked to remove.
function Ui.edge(size: number): number
	return if size < 18 then 1 else 1.5
end

-- White label with the thin dark text edge, one font, type-scaled.
local function ink(env: Env, node: any, level: string)
	local rbx, theme = env.rbx, env.theme
	node.Font = (rbx.Enum.Font :: any)[theme.font]
	node.TextColor3 = color(env, theme.ink)
	node.TextSize = (theme.text :: any)[level] or theme.text.body
	local stroke = rbx.Instance.new("UIStroke")
	stroke.Thickness, stroke.Color = Ui.edge(node.TextSize), color(env, theme.outline)
	stroke.ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Contextual
	stroke.Parent = node
end

-- Press: shrink to 0.94 and spring back on release; hover grows slightly. The scale lives
-- on a UIScale so it never fights the slot layout. Without TweenService (specs) it snaps.
local function lively(env: Env, node: any)
	local rbx = env.rbx
	local scale = rbx.Instance.new("UIScale")
	scale.Parent = node
	local function to(size: number)
		if animates(env) then
			local tweens: any = env.tweens
			tweens
				:Create(scale, rbx.TweenInfo.new(0.25, rbx.Enum.EasingStyle.Back), { Scale = size })
				:Play()
		else
			scale.Scale = size
		end
	end
	on(env, node, "InputBegan", function(input: any)
		if input.UserInputState == rbx.Enum.UserInputState.Begin then
			to(0.94)
		end
	end)
	on(env, node, "InputEnded", function()
		to(1)
	end)
	on(env, node, "MouseEnter", function()
		to(1.05)
	end)
	on(env, node, "MouseLeave", function()
		to(1)
	end)
end

-- Chunky gradient button: label (or icon left of it, or a centred icon alone). No drop
-- shadow (Persia, 12-27: "genuine ai slop"); the press scale is the feedback.
function Ui.button(env: Env, opts: { text: string, icon: string?, onTap: (() -> ())? }): (any, any)
	local rbx, theme = env.rbx, env.theme
	local wrap = rbx.Instance.new("Frame") -- the slot-sized holder the press scales inside
	wrap.BackgroundTransparency = 1
	local b = rbx.Instance.new("TextButton")
	face(env, b, theme.primary, theme.corner)
	b.Size = rbx.UDim2.new(1, 0, 1, 0)
	-- Centred, so the press (lively's UIScale) shrinks it toward its middle, not its corner.
	if rbx.Vector2 then
		b.AnchorPoint = rbx.Vector2.new(0.5, 0.5)
		b.Position = rbx.UDim2.new(0.5, 0, 0.5, 0)
	end
	b.Text = opts.text
	ink(env, b, "body")
	if opts.icon then
		local icon = rbx.Instance.new("ImageLabel")
		icon.Image, icon.BackgroundTransparency = opts.icon, 1
		icon.Size = rbx.UDim2.fromOffset(theme.text.title, theme.text.title)
		local alone = opts.text == ""
		-- UIPadding insets children too, so a labelled icon sits back out in the padding.
		local inset = alone and 0 or theme.text.title + 12
		icon.AnchorPoint = rbx.Vector2.new(alone and 0.5 or 0, 0.5)
		icon.Position = rbx.UDim2.new(alone and 0.5 or 0, alone and 0 or 8 - inset, 0.5, 0)
		icon.Parent = b
		local pad = rbx.Instance.new("UIPadding") -- the label centres in the space right of the icon
		pad.PaddingLeft = rbx.UDim.new(0, inset)
		pad.Parent = b
	end
	if opts.onTap then
		on(env, b, "Activated", opts.onTap)
	end
	lively(env, b)
	b.Parent = wrap
	return wrap, b
end

-- Icon-only square for the side column; a tip label above it names the action while the
-- button is hovered or gamepad-selected (GuiButtons have no tooltip property).
function Ui.iconButton(env: Env, opts: { icon: string, tip: string, onTap: (() -> ())? }): any
	local rbx, theme = env.rbx, env.theme
	local wrap, b = Ui.button(env, { text = "", icon = opts.icon, onTap = opts.onTap })
	local tip = rbx.Instance.new("TextLabel")
	tip.Name, tip.Text, tip.Visible, tip.BackgroundTransparency = "Tip", opts.tip, false, 1
	ink(env, tip, "small")
	tip.AnchorPoint, tip.Position = rbx.Vector2.new(0.5, 1), rbx.UDim2.new(0.5, 0, 0, -4)
	tip.Size = rbx.UDim2.new(3, 0, 0, theme.text.small + 4)
	tip.Parent = wrap
	local shows: { [string]: boolean } =
		{ MouseEnter = true, MouseLeave = false, SelectionGained = true, SelectionLost = false }
	for event, shown in shows do
		on(env, b, event, function()
			tip.Visible = shown
		end)
	end
	return wrap
end

-- Pill currency counter: icon, big abbreviated number, '+' opening the shop.
function Ui.pill(env: Env, opts: { icon: string?, onPlus: (() -> ())? }): (any, any)
	local rbx, theme = env.rbx, env.theme
	local pill = rbx.Instance.new("Frame")
	face(env, pill, theme.shade, theme.corner)
	local list = rbx.Instance.new("UIListLayout")
	list.FillDirection = rbx.Enum.FillDirection.Horizontal
	list.VerticalAlignment = rbx.Enum.VerticalAlignment.Center
	list.Padding = rbx.UDim.new(0, 6)
	list.Parent = pill
	if opts.icon then
		local icon = rbx.Instance.new("ImageLabel")
		icon.Image, icon.BackgroundTransparency = opts.icon, 1
		icon.Size = rbx.UDim2.fromOffset(theme.text.title, theme.text.title)
		icon.Parent = pill
	end
	local number = rbx.Instance.new("TextLabel")
	number.BackgroundTransparency, number.Text = 1, "0"
	number.Size, number.AutomaticSize = rbx.UDim2.new(0, 0, 1, 0), rbx.Enum.AutomaticSize.X
	ink(env, number, "title")
	number.Parent = pill
	if opts.onPlus then
		local wrap = Ui.button(env, { text = "+", onTap = opts.onPlus })
		wrap.Size = rbx.UDim2.fromScale(1, 1) -- the pill's height, kept square
		local square = rbx.Instance.new("UIAspectRatioConstraint")
		square.Parent = wrap
		wrap.Parent = pill
	end
	-- The count rolls from the old number to the new one (#778: "numbers tween when they
	-- change"): a NumberValue tweens and its Changed redraws the text. Without TweenService
	-- (specs) it snaps.
	local shown = rbx.Instance.new("NumberValue")
	shown.Name = "Shown"
	shown.Parent = pill
	local target = 0 -- where the count is heading; a repeat set of it (every frame) is a no-op
	on(env, shown, "Changed", function()
		number.Text = Theme.abbrev(shown.Value)
	end)
	return pill,
		function(n: number)
			if n == target then
				return
			end
			target = n
			if animates(env) then
				local tweens: any = env.tweens
				local ease = rbx.TweenInfo.new(
					Ui.COUNT_SECONDS,
					rbx.Enum.EasingStyle.Quad,
					rbx.Enum.EasingDirection.Out
				)
				tweens:Create(shown, ease, { Value = n }):Play()
			else
				shown.Value = n
				number.Text = Theme.abbrev(n)
			end
		end
end

-- Card panel: rounded body, a coloured header strip with the title and a close X.
function Ui.panel(env: Env, opts: { title: string }): (any, any, any)
	local rbx, theme = env.rbx, env.theme
	local panel = rbx.Instance.new("Frame")
	face(env, panel, theme.shade, theme.corner)
	local header = rbx.Instance.new("Frame")
	face(env, header, theme.primary, theme.corner)
	header.Size = rbx.UDim2.new(1, 0, 0, theme.text.title + 16)
	header.Parent = panel
	local title = rbx.Instance.new("TextLabel")
	title.BackgroundTransparency, title.Text = 1, opts.title
	ink(env, title, "title")
	title.Size = rbx.UDim2.new(1, -48, 1, 0)
	title.Position = rbx.UDim2.fromOffset(12, 0)
	title.Parent = header
	local wrap, close = Ui.button(env, { text = "X" })
	wrap.Size = rbx.UDim2.fromOffset(theme.text.title + 16, theme.text.title + 8)
	wrap.Position = rbx.UDim2.new(1, -(theme.text.title + 22), 0, 4)
	wrap.Parent = header
	local body = rbx.Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = rbx.UDim2.new(1, -16, 1, -(theme.text.title + 32))
	body.Position = rbx.UDim2.fromOffset(8, theme.text.title + 24)
	body.Parent = panel
	-- Each open slides the card up into the place the template laid it out at, with a slight
	-- bounce (#778). Closing cancels a slide still running and puts the card back there, so
	-- the next open starts from the real place; a landed card is left where it is. Without
	-- TweenService (specs) or with reduced motion it just shows.
	local rest: any, slide: any = nil, nil -- the laid-out Position; the slide tween while open
	on(env, panel, "Changed", function(prop: string)
		if prop ~= "Visible" then
			return
		end
		if slide and slide.PlaybackState == rbx.Enum.PlaybackState.Playing then
			slide:Cancel()
			panel.Position = rest
		end
		slide = nil
		if panel.Visible and animates(env) then
			rest = panel.Position
			panel.Position = rest + rbx.UDim2.fromOffset(0, Ui.OPEN_SLIDE)
			local info = rbx.TweenInfo.new(
				Ui.OPEN_SECONDS,
				rbx.Enum.EasingStyle.Back,
				rbx.Enum.EasingDirection.Out
			)
			local tweens: any = env.tweens
			slide = tweens:Create(panel, info, { Position = rest })
			slide:Play()
		end
	end)
	return panel, body, close
end

Ui.face, Ui.ink, Ui.lively, Ui.on = face, ink, lively, on
return Ui
