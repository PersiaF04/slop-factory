--!strict
-- The prize wheel (#1182, part of the #1175 UI upgrade): a paper-craft roulette. A cream face
-- of token-coloured wedges cut with ink seams, a pegged rim of chasing bulbs, and a kite-tipped
-- needle that spins out (shared/Roulette) to the wedge the SERVER already picked, clicking
-- slower and slower and knocked back by every peg. Built once; the only per-frame work is the
-- spin itself, connected for its 4 s and then disconnected. `SpinWheel.mount(deps).root`.
local SpinWheel = {}

export type Deps = {
	rbx: any, -- Instance, UDim2, UDim, Vector2, Color3, Enum, Font, NumberSequence(Keypoint)
	tokens: any, -- shared/Theme base tokens (or an event theme)
	Theme: any, -- shared/Theme
	Roulette: any, -- shared/Roulette
	motion: any, -- client/ui/Motion: reduced motion / Lite snaps the spin and stills the rim
	sfx: { play: (string) -> () },
	onStep: ((number) -> ()) -> () -> (), -- PreRender hook; returns a disconnect
	wait: (number) -> (), -- task.wait
	spawn: (() -> ()) -> any, -- task.spawn
	clock: () -> number, -- os.clock
	parent: any,
	labels: { string }, -- one short label per wedge (prize and odds), from the caller's data
	phone: boolean,
	shown: () -> boolean, -- whether the card is open; the rim sleeps while it is closed
}

function SpinWheel.mount(d: Deps)
	local rbx, tokens, Theme, Roulette = d.rbx, d.tokens, d.Theme, d.Roulette
	local UDim2, n = rbx.UDim2, #d.labels
	local s = Roulette.slice(n)
	local function hex(h: string)
		return rbx.Color3.fromHex(h)
	end
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function disc(size: number, colour: string, parent: any, z: number): any
		local f = new("Frame", {
			Size = UDim2.fromScale(size, size),
			AnchorPoint = rbx.Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (centred on the wheel, inside the slot-placed Daily card)
			BackgroundColor3 = hex(colour),
			BorderSizePixel = 0,
			ZIndex = z,
		}, parent)
		new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, f)
		return f
	end
	-- A point `r` (share of the frame) out from the centre at `deg` clockwise from the top.
	local function polar(deg: number, r: number): any
		local a = math.rad(deg)
		return UDim2.fromScale(0.5 + math.sin(a) * r, 0.5 - math.cos(a) * r) -- device-check: ignore (on the wheel's face)
	end

	local root = new("Frame", {
		Name = "Roulette", -- the Daily card's dress() leaves this subtree in the paper look
		Size = UDim2.new(1, -16, 0, 176), -- fits the title, claim and day grid on a 390px phone
		BackgroundTransparency = 1,
	}, d.parent)
	new(
		"UIAspectRatioConstraint",
		{ AspectRatio = 1, DominantAxis = rbx.Enum.DominantAxis.Height },
		root
	)
	-- The sheet underneath (kraft, nudged down) gives the cut-paper depth; then the ink rim.
	local sheet = disc(1, tokens.kraft, root, 1)
	sheet.Position = UDim2.fromScale(0.5, 0.53) -- device-check: ignore (the offset sheet under the rim)
	local rim = disc(0.97, tokens.ink, root, 2)
	local face = disc(0.8, tokens.paper, rim, 3)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, face)

	-- Wedges: each half of the face clips half-discs (a hard-stepped UIGradient on a circle);
	-- painting them in order leaves each wedge its own colour. Clipping needs an unrotated
	-- face, which is why the needle spins and the wheel stays put.
	local hues = Roulette.colours(tokens, n)
	local K = rbx.NumberSequenceKeypoint
	local step =
		rbx.NumberSequence.new({ K.new(0, 1), K.new(0.499, 1), K.new(0.501, 0), K.new(1, 0) })
	local halves = {}
	for i, x in { 0.5, 0 } do -- right half: [0, 180); left half: [180, 360)
		halves[i] = new("Frame", {
			Size = UDim2.fromScale(0.5, 1),
			Position = UDim2.fromScale(x, 0), -- device-check: ignore (one half of the face)
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 4,
		}, face)
	end
	local function paint(from: number, colour: string, z: number)
		local half = if from < 180 then halves[1] else halves[2]
		local f = new("Frame", {
			Size = UDim2.fromScale(2, 1),
			Position = UDim2.fromScale(if from < 180 then -1 else 0, 0), -- device-check: ignore (the face, seen through one half)
			BackgroundColor3 = hex(colour),
			BorderSizePixel = 0,
			ZIndex = z,
		}, half)
		new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, f)
		new("UIGradient", { Transparency = step, Rotation = from }, f)
	end
	paint(0, hues[1], 4)
	paint(180, hues[Roulette.wedge(180, n)], 4)
	for i = 2, n do
		local from = (i - 1) * s
		if from ~= 180 then
			paint(from, hues[i], 4 + i)
		end
	end
	for i = 1, n do
		local edge, mid = (i - 1) * s, (i - 0.5) * s
		new("Frame", { -- the ink seam where two wedges were cut
			Size = UDim2.new(0, Theme.stroke.regular, 0.5, 0),
			AnchorPoint = rbx.Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (from the face's centre)
			Rotation = edge,
			BackgroundColor3 = hex(tokens.ink),
			BorderSizePixel = 0,
			ZIndex = 20,
		}, face)
		local peg = disc(0.06, tokens.paper, face, 21)
		peg.Position = polar(edge, 0.45) -- device-check: ignore (a peg at the wedge's edge)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.hairline }, peg)
		local ink = if Theme.contrast(tokens.ink, hues[i])
				>= Theme.contrast(tokens.chalk, hues[i])
			then tokens.ink
			else tokens.chalk
		new("TextLabel", { -- along the radius, never upside down
			Size = UDim2.fromScale(0.4, 0.26), -- two lines: the prize over its odds
			AnchorPoint = rbx.Vector2.new(0.5, 0.5),
			Position = polar(mid, 0.31), -- device-check: ignore (on its wedge)
			Rotation = if mid < 180 then mid - 90 else mid + 90,
			BackgroundTransparency = 1,
			Text = d.labels[i],
			TextColor3 = hex(ink),
			FontFace = Theme.font("number", rbx.Font, rbx.Enum),
			TextSize = Theme.size("label", d.phone),
			LineHeight = 0.9,
			ZIndex = 22,
		}, face)
	end

	-- The light-bulb rim: one loop steps the chase, sleeping while the card is closed and
	-- holding a still pattern under reduced motion / Lite.
	local bulbs, lit, dim = {}, hex(tokens.premium), hex(Theme.mix(tokens.premium, tokens.ink, 0.6))
	for i = 1, Roulette.BULBS do
		bulbs[i] = disc(0.055, tokens.premium, rim, 5)
		bulbs[i].Position = polar((i - 0.5) * 360 / Roulette.BULBS, 0.455) -- device-check: ignore (on the rim)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.hairline }, bulbs[i])
	end
	local mode, beat, flash = "idle", 0, 0
	d.spawn(function()
		while root.Parent do
			local m = if not d.motion.enabled() then "still" elseif flash > 0 then "win" else mode
			d.wait(Roulette.BEAT[m] or Roulette.BEAT.idle)
			if d.shown() then
				beat, flash = beat + 1, math.max(0, flash - 1)
				for i, b in bulbs do
					b.BackgroundColor3 = if Roulette.lit(i, beat, m) then lit else dim
				end
			end
		end
	end)

	-- The needle: an accent shaft with a kite-diamond tip, turning on an ink-and-gold hub.
	local needle = disc(1, tokens.ink, face, 30)
	needle.BackgroundTransparency = 1
	for _, part in { { 0.07, 0.36, 0, 0.5 }, { 0.13, 0.13, 45, 0.16 } } do
		local f = new("Frame", {
			Size = UDim2.fromScale(part[1], part[2]),
			AnchorPoint = rbx.Vector2.new(0.5, if part[3] == 0 then 1 else 0.5),
			Position = UDim2.fromScale(0.5, part[4]), -- device-check: ignore (on the needle)
			Rotation = part[3],
			BackgroundColor3 = hex(tokens.accent),
			BorderSizePixel = 0,
			ZIndex = 31,
		}, needle)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, f)
	end
	disc(0.5, tokens.premium, disc(0.2, tokens.ink, face, 32), 33)

	local wheel, spinning = { root = root }, false
	function wheel.busy(): boolean
		return spinning
	end
	-- Spin to wedge `index` (the server's pick), then `done`; at once under reduced motion.
	function wheel.spin(index: number, done: () -> ())
		local from = needle.Rotation % 360
		local to = Roulette.target(from, index, n, math.random() * 2 - 1)
		if not d.motion.enabled() then
			needle.Rotation = to
			return done()
		end
		spinning, mode = true, "spin"
		local over, start, peg = Roulette.over(n), d.clock(), Roulette.peg(from, n)
		local hit, heard = -math.huge, nil
		local stop: () -> ()
		stop = d.onStep(function()
			local now = d.clock()
			local t = (now - start) / Roulette.TIME
			local a = Roulette.angle(from, to, t, over)
			if Roulette.peg(a, n) ~= peg then
				peg, hit = Roulette.peg(a, n), now
				if Roulette.audible(now, heard) then
					heard = now
					d.sfx.play("wheelTick")
				end
			end
			needle.Rotation = a + Roulette.flick(now - hit)
			if t >= 1 then
				stop()
				needle.Rotation, spinning, mode, flash = to, false, "idle", 12 -- ~1.7 s of win flash
				done()
			end
		end)
	end
	return wheel
end

return SpinWheel
