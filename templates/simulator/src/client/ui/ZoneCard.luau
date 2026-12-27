--!strict
-- The sky-zone title card (#1142, change 11 of #1131): a torn-paper strip on the Transition
-- layer, placed through Slots.zoneCard, the zone's name over its altitude. `show` sweeps the
-- paper face in from the left, holds it Motion.WORLD.hold and sweeps it out to the right;
-- reduced motion or Lite snap the sweeps (Motion) but the card still holds to be read.
local Motion = require("./Motion")

local ZoneCard = {}

ZoneCard.TEETH = 26 -- torn-edge nibs along each long side
ZoneCard.MAX_HEIGHT = 120 -- px: Slots.zoneCard's share, capped on tall screens

export type Env = {
	motion: any,
	layer: any, -- the Transition ScreenGui
	place: (gui: any) -> (), -- Fit.apply(gui, Slots.zoneCard)
	tokens: any, -- shared/Theme
	phone: () -> boolean, -- Device smallScreen, read per card (a phone can rotate)
	delay: (seconds: number, fn: () -> ()) -> (), -- task.delay
	rbx: any, -- Instance, UDim2, Color3, Vector2, Enum, Font
}

-- A slot-placed holder; in it the paper face that sweeps: nibbed edges, two centred lines.
local function build(env: Env)
	local rbx, tokens = env.rbx, env.tokens
	local UDim2, Vector2, Enum = rbx.UDim2, rbx.Vector2, rbx.Enum
	local function new(class: string, props: { [string]: any }, parent: any): any
		local i = rbx.Instance.new(class)
		for k, v in props do
			i[k] = v
		end
		i.Parent = parent
		return i
	end
	local holder =
		new("Frame", { Name = "ZoneCard", BackgroundTransparency = 1, Visible = false }, env.layer)
	env.place(holder)
	new("UISizeConstraint", { MaxSize = Vector2.new(math.huge, ZoneCard.MAX_HEIGHT) }, holder)
	local paper = rbx.Color3.fromHex(tokens.base.paper)
	local face =
		new("Frame", { Name = "Face", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 }, holder)
	face.BackgroundColor3 = paper
	for k = 1, ZoneCard.TEETH do
		for _, edge in { 0, 1 } do
			local s = (9 + (k * 7 + edge * 3) % 6) / 100 -- uneven nibs read as torn, not zig-zag
			local nib = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromScale(s, s), -- of the face's height (RelativeYY): square nibs
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Rotation = 45 + (k % 3) * 8,
				BackgroundColor3 = paper,
				BorderSizePixel = 0,
			}, face)
			nib.Position = UDim2.fromScale((k - 0.5) / ZoneCard.TEETH, edge) -- device-check: ignore (a torn-edge nib on the card's face, not HUD layout)
		end
	end
	new("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, face)
	local ink = rbx.Color3.fromHex(tokens.textOn(tokens.base, "paper"))
	local function line(role: string, order: number): any
		return new("TextLabel", {
			Name = role,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0.84, 0), -- side margins clear a landscape notch
			AutomaticSize = Enum.AutomaticSize.Y,
			FontFace = tokens.font(role, rbx.Font, Enum),
			TextColor3 = ink,
			TextWrapped = true,
			LayoutOrder = order,
			ZIndex = 2,
		}, face)
	end
	return holder, face, line("heading", 1), line("label", 2)
end

function ZoneCard.new(env: Env)
	local holder, face, title, sub = build(env)
	local UDim2 = env.rbx.UDim2

	-- Sweep the face to x (-1 off the left, 0 across, 1 off the right), then `fn`.
	local function sweep(x: number, fn: () -> ())
		local goal = UDim2.fromScale(x, 0) -- device-check: ignore (the sweep's offset inside Slots.zoneCard)
		local tween = env.motion.tween(face, "wipe", { Position = goal })
		if tween then
			tween.Completed:Once(fn)
		else
			fn() -- Motion's gate set it at once
		end
	end

	local c = {}
	function c.show(name: string, line: string, landed: () -> (), done: () -> ())
		local phone = env.phone()
		title.TextSize, sub.TextSize =
			env.tokens.size("heading", phone), env.tokens.size("label", phone)
		title.Text, sub.Text = name, line
		face.Position = UDim2.fromScale(-1, 0) -- device-check: ignore (the sweep's start, off the left)
		holder.Visible = true
		sweep(0, function()
			landed()
			env.delay(Motion.WORLD.hold.time, function()
				sweep(1, function()
					holder.Visible = false
					done()
				end)
			end)
		end)
	end
	c.card, c.face = holder, face
	return table.freeze(c)
end

return table.freeze(ZoneCard)
