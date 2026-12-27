--!strict
-- CompassStrip (#1200): the HUD minimap on touch screens, a paper compass tape under the goal
-- line. Ink ticks slide past an accent notch as the camera turns, lettered on the cardinals;
-- thermals ride the tape as sky dots and chests as gold tabs (faded while they cool down); the
-- objective is an accent diamond, pinned to the nearer end when it is behind you, its distance
-- on an ink chip at the tape's right end. Built once on Theme tokens; draw() only moves and shows.
-- The objective pulses when it changes, through Motion (settled at once under reduced motion).
-- deps: rbx, theme (shared/Theme), motion, phone, tokens?; draw() takes a View.
local PaperKit = require("./PaperKit")
local CompassStrip = {}

CompassStrip.TICKS = 11 -- ticks in view at most: MiniMap.FOV over 15 degrees, both ends
CompassStrip.POOL = 3 -- dots of each kind (MiniMap.NEAR)
CompassStrip.CHIP = { phone = 96, wide = 124 } -- px for "1.2K studs" in Theme's label size
CompassStrip.MAX = 36 -- px: the strip never grows taller than a phone needs

export type View = {
	ticks: { { t: number, label: string? } },
	thermals: { number },
	chests: { { t: number, ready: boolean } },
	objective: { id: string, t: number, text: string }?,
}

function CompassStrip.new(deps: any)
	local r, T, motion = deps.rbx, deps.theme, deps.motion
	local k = PaperKit.new(deps)
	local K, UDim2 = k.tokens, r.UDim2
	local frame = k.box(nil)
	frame.Name, frame.Size = "CompassStrip", UDim2.fromScale(1, 1)
	local chipW = if deps.phone then CompassStrip.CHIP.phone else CompassStrip.CHIP.wide
	local cap = r.Instance.new("UISizeConstraint")
	cap.MaxSize, cap.Parent = r.Vector2.new(math.huge, CompassStrip.MAX), frame
	local shadow = k.box(frame, K.ink, -1)
	shadow.Size, shadow.BackgroundTransparency = UDim2.new(1, -chipW - 6, 1, 0), 0.7
	k.at(shadow, 0, 0, 0, 2, 0, 3)
	local tape = k.box(frame, K.paper, -1, T.stroke.bold)
	tape.Size, tape.ClipsDescendants = UDim2.new(1, -chipW - 6, 1, 0), true
	local grain = r.Instance.new("UIGradient")
	grain.Rotation, grain.Color =
		90, r.ColorSequence.new(k.hex(K.chalk), k.hex(T.mix(K.paper, K.kraft, 0.3)))
	grain.Parent = tape
	local function piece(at: any, colour: string?, z: number, w: number, h: number, round: boolean?)
		local p = k.box(at, colour, if round then -1 else nil)
		p.ZIndex, p.Size, p.Visible = z, UDim2.fromScale(w, h), false
		return p
	end
	local ticks = {}
	for i = 1, CompassStrip.TICKS do -- a bar on the top edge, or a letter on a cardinal
		local bar = piece(tape, K.ink, 2, 0.006, 0.3)
		local letter = k.label(tape, "label", K.ink)
		letter.ZIndex, letter.Size, letter.Visible = 3, UDim2.fromScale(0.08, 1), false
		ticks[i] = { bar = bar, letter = letter }
	end
	local byHeight = r.Enum.SizeConstraint.RelativeYY
	local notch = piece(tape, K.accent, 5, 0.5, 0.5) -- half shows: a pointer down from the rim
	notch.Rotation, notch.Visible, notch.SizeConstraint = 45, true, byHeight
	k.at(notch, 0.5, 0.5, 0.5, 0, 0, 0)
	local dots, tabs = {}, {}
	for i = 1, CompassStrip.POOL do
		dots[i] = piece(tape, K.sky, 4, 0.34, 0.34, true)
		tabs[i] = piece(tape, K.premium, 4, 0.3, 0.36)
		dots[i].SizeConstraint, tabs[i].SizeConstraint = byHeight, byHeight
		k.outline(dots[i], T.stroke.hairline)
		k.outline(tabs[i], T.stroke.hairline)
	end
	local goal = piece(tape, K.accent, 6, 0.42, 0.42)
	goal.Rotation, goal.SizeConstraint = 45, byHeight
	k.outline(goal, T.stroke.regular)
	local chip = piece(frame, K.ink, 6, 0, 1, true)
	chip.Size = UDim2.new(0, chipW, 1, 0)
	k.at(chip, 1, 0, 1, 0, 0, 0)
	local distance = k.label(chip, "label", K.chalk)
	distance.Size, distance.ZIndex = UDim2.fromScale(1, 1), 7

	local shown: string? = nil
	local function place(g: any, t: number, y: number)
		g.Visible = true
		k.at(g, 0.5, 0.5, t, 0, y, 0)
	end
	local function draw(view: View)
		for i, tick in ticks do
			local mark = view.ticks[i]
			tick.bar.Visible, tick.letter.Visible = false, false
			if mark and mark.label then
				place(tick.letter, mark.t, 0.5)
				tick.letter.Text = mark.label
			elseif mark then
				place(tick.bar, mark.t, 0.15)
			end
		end
		for i = 1, CompassStrip.POOL do
			local th, ch = view.thermals[i], view.chests[i]
			dots[i].Visible, tabs[i].Visible = false, false
			if th then
				place(dots[i], th, 0.8)
			end
			if ch then
				place(tabs[i], ch.t, 0.8)
				tabs[i].BackgroundColor3 =
					k.hex(if ch.ready then K.premium else T.mix(K.premium, K.paper, 0.6))
			end
		end
		local o = view.objective
		goal.Visible, chip.Visible = o ~= nil, o ~= nil
		if o then
			place(goal, o.t, 0.5)
			distance.Text = o.text
			if o.id ~= shown then
				motion.scale(goal, "pulse")
			end
		end
		shown = o and o.id
	end

	return { frame = frame, draw = draw }
end

return table.freeze(CompassStrip)
