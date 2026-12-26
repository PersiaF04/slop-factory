--!strict
-- Styled HUD primitives (#778): every game builds buttons, pills and panels from a Theme
-- instead of hand-rolled Frames, so the whole factory shares one look — chunky rounded
-- gradient buttons with a dark stroke and drop shadow, pill counters, card panels.
-- `env` carries { rbx = the roblox stdlib, theme = Theme.fromSpec(...), tweens = TweenService
-- or nil in specs, on = (node, event, fn) or nil to Connect the real signal }. Lune has no
-- GUI events, so specs pass `on` to record and fire them. Press 0.94 + spring back, hover grow.

local Theme = require("./Theme")

export type Env = { rbx: any, theme: Theme.Theme, tweens: any?, on: ((any, string, any) -> ())? }

local Ui = {}

local function on(env: Env, node: any, event: string, fn: any)
	if env.on then
		env.on(node, event, fn)
	else
		node[event]:Connect(fn)
	end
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
	local grad = rbx.Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = rbx.ColorSequence.new({
		rbx.ColorSequenceKeypoint.new(0, color(env, Theme.lift(fill, 0.22))),
		rbx.ColorSequenceKeypoint.new(1, color(env, fill)),
	})
	grad.Parent = node
	local stroke = rbx.Instance.new("UIStroke")
	stroke.Thickness, stroke.Color = theme.stroke, color(env, theme.outline)
	stroke.ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border
	stroke.Parent = node
end

-- White label with the dark text stroke, one font, type-scaled.
local function ink(env: Env, node: any, level: string)
	local rbx, theme = env.rbx, env.theme
	node.Font = (rbx.Enum.Font :: any)[theme.font]
	node.TextColor3 = color(env, theme.ink)
	node.TextSize = (theme.text :: any)[level] or theme.text.body
	local stroke = rbx.Instance.new("UIStroke")
	stroke.Thickness, stroke.Color = 2, color(env, theme.outline)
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
		if env.tweens then
			env.tweens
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

-- Chunky gradient button: label (or icon left of it, or a centred icon alone) on a 4 px
-- darker shadow frame.
function Ui.button(env: Env, opts: { text: string, icon: string?, onTap: (() -> ())? }): (any, any)
	local rbx, theme = env.rbx, env.theme
	local wrap = rbx.Instance.new("Frame") -- the shadow, so the button can sink onto it
	wrap.BackgroundTransparency = 1
	local shadow = rbx.Instance.new("Frame")
	face(env, shadow, Theme.shade(theme.primary, 0.45), theme.corner)
	shadow.Size, shadow.Position = rbx.UDim2.new(1, 0, 1, 0), rbx.UDim2.fromOffset(0, theme.shadow)
	shadow.Parent = wrap
	local b = rbx.Instance.new("TextButton")
	face(env, b, theme.primary, theme.corner)
	b.Size = rbx.UDim2.new(1, 0, 1, -theme.shadow)
	b.Text = opts.text
	ink(env, b, "body")
	if opts.icon then
		local icon = rbx.Instance.new("ImageLabel")
		icon.Image, icon.BackgroundTransparency = opts.icon, 1
		icon.Size = rbx.UDim2.fromOffset(theme.text.title, theme.text.title)
		local alone = opts.text == ""
		icon.AnchorPoint = rbx.Vector2.new(alone and 0.5 or 0, 0.5)
		icon.Position = rbx.UDim2.new(alone and 0.5 or 0, alone and 0 or 8, 0.5, 0)
		icon.Parent = b
		local pad = rbx.Instance.new("UIPadding") -- the label centres in the space right of the icon
		pad.PaddingLeft = rbx.UDim.new(0, alone and 0 or theme.text.title + 12)
		pad.Parent = b
	end
	if opts.onTap then
		on(env, b, "Activated", opts.onTap)
	end
	lively(env, b)
	b.Parent = wrap
	return wrap, b
end

Ui.face, Ui.ink, Ui.lively = face, ink, lively
return Ui
