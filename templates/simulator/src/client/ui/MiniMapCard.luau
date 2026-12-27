--!strict
-- MiniMapCard (#1200, readable redo for #1562): the HUD minimap on desktop and console, a
-- north-up card read in a second (Persia, 12-27: "what am i even looking at here bro"). A deep
-- sky sheet in a kraft frame (no drop shadow); zone pads are light sky islands with their name
-- in white over a thin ink outline, yours ringed in chalk; you are a chalk arrow on an ink edge
-- turned to the camera's heading; the next goal is an accent diamond on an accent guide line,
-- and an accent chip under the card names it with its distance. Thermals and chests stay off
-- the card: fewer markers. Every piece is built once; draw() only moves and shows them. The goal
-- pulses when it changes, through Motion, so reduced motion and Lite settle it at once.
-- deps: rbx, theme (shared/Theme), motion, text (MiniMap.TEXT), phone?, tokens?; draw(View).
local PaperKit = require("./PaperKit")
local MiniMapCard = {}

MiniMapCard.GOAL = 0.13 -- the goal diamond, in map heights
MiniMapCard.ARROW = 0.2 -- your arrow, in map heights
MiniMapCard.ZONES = 6 -- zone pads drawn at most (the card clips the rest)
MiniMapCard.INK = 1 -- px: the white labels' ink outline (shared/TextInk.outlineFor, label size)

export type View = {
	heading: number,
	zones: { { u: number, v: number, w: number, here: boolean, name: string? } },
	objective: { id: string, u: number, v: number, text: string, name: string? }?,
}

function MiniMapCard.new(deps: any)
	local r, T, motion = deps.rbx, deps.theme, deps.motion
	local k = PaperKit.new(deps)
	local K, UDim2 = k.tokens, r.UDim2
	local frame = k.box(nil)
	frame.Name, frame.Size = "MiniMap", UDim2.fromScale(1, 1)
	-- A square token-coloured piece, `scale` of its parent's height at (x, y), on layer `z`.
	local function piece(at: any, colour: string?, round, weight, z, scale, x, y): any
		local p = k.box(at, colour, round, weight)
		p.ZIndex = z
		k.square(p, scale, x, y)
		return p
	end
	-- White text with a thin ink outline (shared/TextInk): it sits on sky, accent and ink.
	local function inked(at: any, role: string, z: number): any
		local l = k.label(at, role, K.chalk)
		l.ZIndex, l.TextScaled = z, false
		k.outline(l, MiniMapCard.INK)
		return l
	end
	local card = piece(frame, K.kraft, T.radius.large, T.stroke.bold, 1, 0.84, 0.5, 0.42)
	local map = piece(card, K.skyDeep, T.radius.small, T.stroke.regular, 1, 0.88, 0.5, 0.5)
	map.ClipsDescendants = true
	local tab = piece(card, K.ink, -1, nil, 2, 0.17, 0.5, 0.02) -- the north tab on the top edge
	local north = inked(tab, "label", 3)
	north.Size, north.Text = UDim2.fromScale(1, 1), deps.text.north

	local zones: { any } = {}
	for i = 1, MiniMapCard.ZONES do -- an island pad with its name across its top
		local pad = piece(map, K.sky, T.radius.small, T.stroke.hairline, 2, 0, 0.5, 0.5)
		pad.SizeConstraint, pad.Visible = r.Enum.SizeConstraint.RelativeXY, false
		local name = inked(pad, "label", 3)
		name.Size, name.TextWrapped = UDim2.fromScale(1, 0.4), true
		k.at(name, 0.5, 0, 0.5, 0, 0.06, 0)
		zones[i] = { pad = pad, ring = pad:FindFirstChildOfClass("UIStroke"), name = name }
	end
	local line = k.box(map, K.accent) -- the guide from you to the goal
	line.ZIndex, line.Visible, line.SizeConstraint = 4, false, r.Enum.SizeConstraint.RelativeYY
	local goal = piece(map, K.accent, T.radius.small / 2, T.stroke.bold, 5, MiniMapCard.GOAL, 0, 0)
	goal.Rotation, goal.Visible = 45, false
	piece(goal, K.chalk, -1, nil, 6, 0.4, 0.5, 0.5)
	-- You: a chalk chevron of two ink-edged bars meeting at the nose, turned with the camera.
	local arrow = piece(map, nil, nil, nil, 7, MiniMapCard.ARROW, 0.5, 0.5)
	for _, side in { -1, 1 } do
		local bar = k.box(arrow, K.chalk, T.radius.small / 2, T.stroke.bold)
		bar.ZIndex, bar.Size, bar.Rotation = 8, UDim2.fromScale(0.26, 0.78), side * 32
		k.at(bar, 0.5, 0, 0.5 + side * 0.2, 0, 0.06, 0)
	end
	local chip = k.box(frame, K.accent, -1, T.stroke.regular)
	chip.AutomaticSize, chip.Visible = r.Enum.AutomaticSize.X, false
	chip.Size = UDim2.fromScale(0, 0.15)
	k.at(chip, 0.5, 1, 0.5, 0, 1, 0)
	local label = inked(chip, "label", 2)
	label.Size, label.AutomaticSize = UDim2.fromScale(0, 1), r.Enum.AutomaticSize.X
	local pad = r.Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight, pad.Parent = r.UDim.new(0, 12), r.UDim.new(0, 12), chip

	local shown: string? = nil
	local function draw(view: View)
		arrow.Rotation = view.heading
		for i, box in zones do
			local z = view.zones[i]
			box.pad.Visible = z ~= nil
			if z then
				k.at(box.pad, 0.5, 0.5, z.u, 0, z.v, 0)
				box.pad.Size = UDim2.fromScale(z.w, z.w)
				box.ring.Color = k.hex(if z.here then K.chalk else K.ink)
				box.ring.Thickness = if z.here then T.stroke.bold else T.stroke.hairline
				box.name.Text = z.name or ""
			end
		end
		local o = view.objective
		goal.Visible, chip.Visible, line.Visible = o ~= nil, o ~= nil, o ~= nil
		if o then
			k.at(goal, 0.5, 0.5, o.u, 0, o.v, 0)
			local du, dv = o.u - 0.5, o.v - 0.5 -- the map is square, so u and v share a unit
			line.Size = UDim2.fromScale(0.025, math.sqrt(du * du + dv * dv))
			line.Rotation = math.deg(math.atan2(du, -dv))
			k.at(line, 0.5, 0.5, 0.5 + du / 2, 0, 0.5 + dv / 2, 0)
			label.Text = if o.name then string.format(deps.text.goal, o.name, o.text) else o.text
			if o.id ~= shown then
				motion.scale(goal, "pulse")
			end
		end
		shown = o and o.id
	end

	return { frame = frame, draw = draw }
end

return table.freeze(MiniMapCard)
