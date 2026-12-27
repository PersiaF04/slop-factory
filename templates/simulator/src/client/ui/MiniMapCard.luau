--!strict
-- MiniMapCard (#1200): the HUD minimap on desktop and console, a north-up paper map card lifted
-- on an ink shadow. Zone pads are tinted squares (yours ringed in the accent), thermals sky
-- swirls, chests gold boxes (faded while their cooldown runs), the objective an accent diamond
-- with its distance on an ink chip, and you a paper kite turned to the camera's heading. Every
-- piece is a token-coloured Frame built once; draw() only moves and shows them. The objective
-- pulses when it changes, through Motion, so reduced motion and Lite settle it at once.
-- deps: rbx, theme (shared/Theme), motion, text (MiniMap.TEXT), tokens?; draw() takes a View.
local PaperKit = require("./PaperKit")
local MiniMapCard = {}

MiniMapCard.MARK = 0.1 -- a thermal or chest glyph, in map heights
MiniMapCard.POOL = 3 -- glyphs of each kind (MiniMap.NEAR)

export type View = {
	heading: number,
	zones: { { u: number, v: number, w: number, here: boolean } },
	thermals: { { u: number, v: number } },
	chests: { { u: number, v: number, ready: boolean } },
	objective: { id: string, u: number, v: number, text: string }?,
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
		p.ZIndex, p.Visible = z, z ~= 3 and z ~= 5 -- markers and the objective wait for draw()
		k.square(p, scale, x, y)
		return p
	end
	piece(frame, K.ink, T.radius.large, nil, 1, 0.84, 0.5, 0.44).BackgroundTransparency = 0.7
	local card = piece(frame, K.kraft, T.radius.large, T.stroke.bold, 1, 0.84, 0.5, 0.42)
	local map = piece(card, K.paper, T.radius.small, T.stroke.hairline, 1, 0.86, 0.5, 0.5)
	map.ClipsDescendants = true
	local grain = r.Instance.new("UIGradient")
	grain.Rotation, grain.Color =
		90, r.ColorSequence.new(k.hex(K.chalk), k.hex(T.mix(K.paper, K.kraft, 0.25)))
	grain.Parent = map
	local tab = piece(card, K.ink, -1, nil, 2, 0.17, 0.5, 0.02) -- the north tab on the top edge
	local north = k.label(tab, "heading", K.chalk)
	north.Size, north.Text, north.ZIndex = UDim2.fromScale(1, 1), deps.text.north, 3

	local small, M = T.radius.small / 2, MiniMapCard.MARK
	local thermals, chests = {}, {}
	for i = 1, MiniMapCard.POOL do -- a swirl: a chalk eye in a sky ring; a chest: a kraft lid on gold
		thermals[i] = piece(map, K.sky, -1, T.stroke.regular, 3, M, 0.5, 0.5)
		piece(thermals[i], K.chalk, -1, nil, 4, 0.5, 0.5, 0.5)
		chests[i] = piece(map, K.premium, small, T.stroke.regular, 3, M, 0.5, 0.5)
		piece(chests[i], K.kraft, nil, nil, 4, 0.3, 0.5, 0.32)
	end
	local goal = piece(map, K.accent, small, T.stroke.bold, 5, M * 1.1, 0.5, 0.5)
	goal.Rotation = 45
	piece(goal, K.chalk, -1, nil, 6, 0.36, 0.5, 0.5)
	local chip = k.box(frame, K.ink, -1)
	chip.AutomaticSize, chip.Visible = r.Enum.AutomaticSize.X, false
	chip.Size = UDim2.fromScale(0, 0.15)
	k.at(chip, 0.5, 1, 0.5, 0, 1, 0)
	local distance = k.label(chip, "number", K.chalk)
	distance.Size, distance.AutomaticSize = UDim2.fromScale(0, 1), r.Enum.AutomaticSize.X
	local pad = r.Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight, pad.Parent = r.UDim.new(0, 10), r.UDim.new(0, 10), chip
	local kite = piece(map, nil, nil, nil, 7, 0.16, 0.5, 0.5) -- you: a paper kite, nose ahead
	piece(kite, K.chalk, small, T.stroke.bold, 8, 0.5, 0.5, 0.38).Rotation = 45
	piece(kite, K.accent, -1, T.stroke.regular, 8, 0.22, 0.5, 0.86)

	local zones: { any } = {}
	local shown: string? = nil
	local function place(g: any, u: number, v: number)
		g.Visible = true
		k.at(g, 0.5, 0.5, u, 0, v, 0)
	end
	local function draw(view: View)
		kite.Rotation = view.heading
		for i, z in view.zones do
			local box = zones[i]
			if not box then
				box = piece(map, K.sky, small, T.stroke.hairline, 2, 0, 0.5, 0.5)
				zones[i] = box
			end
			place(box, z.u, z.v)
			box.Size = UDim2.fromScale(z.w, z.w)
			box.BackgroundTransparency = if z.here then 0.55 else 0.75
			local ring = box:FindFirstChildOfClass("UIStroke")
			ring.Color = k.hex(if z.here then K.accent else K.ink)
			ring.Thickness = if z.here then T.stroke.regular else T.stroke.hairline
		end
		for i = #view.zones + 1, #zones do
			zones[i].Visible = false
		end
		for i = 1, MiniMapCard.POOL do
			local th, ch = view.thermals[i], view.chests[i]
			thermals[i].Visible, chests[i].Visible = false, false
			if th then
				place(thermals[i], th.u, th.v)
			end
			if ch then
				place(chests[i], ch.u, ch.v)
				chests[i].BackgroundColor3 =
					k.hex(if ch.ready then K.premium else T.mix(K.premium, K.paper, 0.6))
			end
		end
		local o = view.objective
		goal.Visible, chip.Visible = o ~= nil, o ~= nil
		if o then
			place(goal, o.u, o.v)
			distance.Text = o.text
			if o.id ~= shown then
				motion.scale(goal, "pulse")
			end
		end
		shown = o and o.id
	end

	return { frame = frame, draw = draw }
end

return table.freeze(MiniMapCard)
