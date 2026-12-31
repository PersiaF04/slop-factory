--!strict
-- The prize wheel (#1182, part of the #1175 UI upgrade; rebuilt on Persia's 12-27 round): a
-- bright roulette. Token-coloured wedges cut with white seams and gold pegs, each naming its
-- prize big in white over its odds, on a purple rim of chasing gold bulbs. The wheel itself
-- spins out (shared/Roulette) under a fixed kite pointer to the wedge the SERVER already
-- picked, clicking slower and slower while every peg knocks the pointer. Built once; the only
-- per-frame work is the spin itself, connected for its 4 s and then disconnected.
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
		Size = UDim2.new(1, -16, 0, 210), -- the card's hero; the Daily sheet scrolls on a phone
		BackgroundTransparency = 1,
	}, d.parent)
	new(
		"UIAspectRatioConstraint",
		{ AspectRatio = 1, DominantAxis = rbx.Enum.DominantAxis.Height },
		root
	)
	-- The purple rim in a gold ring, flat (no drop shadow under it, Persia 12-27).
	local rim = disc(0.97, tokens.kraft, root, 2)
	new("UIStroke", { Color = hex(tokens.premium), Thickness = Theme.stroke.bold }, rim)
	-- The face spins inside a CanvasGroup: it rotates as one picture, so the half-disc clipping
	-- below (which needs unrotated frames) still holds while the whole wheel turns.
	local spinner = new("CanvasGroup", {
		Size = UDim2.fromScale(0.8, 0.8),
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (centred in the rim)
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, rim)
	local face = disc(1, tokens.paper, spinner, 3)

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
	local labels, winStrokes = {}, {}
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
		-- The white seam, in a face-sized holder that turns: a GuiObject turns about its middle,
		-- so a turned half-length seam swung ~22 degrees off its edge (the white cross).
		local holder = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			Rotation = edge,
			BackgroundTransparency = 1,
			ZIndex = 20,
		}, face)
		new("Frame", {
			Size = UDim2.new(0, Theme.stroke.regular, 0.5, 0),
			AnchorPoint = rbx.Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (from the face's centre)
			BackgroundColor3 = hex(tokens.paper),
			BorderSizePixel = 0,
			ZIndex = 20,
		}, holder)
		local peg = disc(0.06, tokens.premium, face, 21)
		peg.Position = polar(edge, 0.45) -- device-check: ignore (a peg at the wedge's edge)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.hairline }, peg)
		-- The prize big in white over its odds, small (the TextInk look: white, thin ink outline).
		local prize, odds = string.match(d.labels[i], "^([^\n]*)\n?(.*)$")
		local label = new("TextLabel", { -- along the radius, never upside down at rest
			Size = UDim2.fromScale(0.42, 0.26),
			AnchorPoint = rbx.Vector2.new(0.5, 0.5),
			Position = polar(mid, 0.3), -- device-check: ignore (on its wedge)
			Rotation = if mid < 180 then mid - 90 else mid + 90,
			BackgroundTransparency = 1,
			RichText = true,
			Text = if odds ~= ""
				then `{prize}\n<font size="{Theme.size("body", d.phone)}">{odds}</font>`
				else prize,
			TextColor3 = hex(tokens.chalk),
			FontFace = Theme.font("number", rbx.Font, rbx.Enum),
			TextSize = Theme.size("number", d.phone),
			LineHeight = 0.85,
			ZIndex = 22,
		}, face)
		winStrokes[i] = new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, label)
		labels[i] = label
	end

	-- The light-bulb rim: one loop steps the chase, sleeping while the card is closed and
	-- holding a still pattern under reduced motion / Lite.
	local bulbs, lit, dim =
		{}, hex(tokens.premium), hex(Theme.mix(tokens.premium, tokens.kraft, 0.65))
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

	-- The fixed slim needle: a shaft and small diamond whose downward point dips into the ring.
	local pointer = new("Frame", {
		Name = "Needle",
		Size = UDim2.fromScale(0.08, 0.17),
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.08), -- device-check: ignore (over the rim's top)
		BackgroundTransparency = 1,
		ZIndex = 40,
	}, root)
	local shaft = new("Frame", {
		Size = UDim2.fromScale(0.24, 0.62),
		AnchorPoint = rbx.Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0), -- device-check: ignore (inside the needle holder)
		BackgroundColor3 = hex(tokens.close),
		BorderSizePixel = 0,
		ZIndex = 40,
	}, pointer)
	new("UIStroke", { Color = hex(tokens.paper), Thickness = Theme.stroke.hairline }, shaft)
	local tip = new("Frame", {
		Name = "NeedleTip",
		Size = UDim2.fromScale(0.5, 0.28),
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.67), -- device-check: ignore (inside the needle holder)
		Rotation = 45,
		BackgroundColor3 = hex(tokens.close),
		BorderSizePixel = 0,
		ZIndex = 41,
	}, pointer)
	new("UIStroke", { Color = hex(tokens.paper), Thickness = Theme.stroke.hairline }, tip)
	local hub = disc(0.18, tokens.paper, root, 35)
	disc(0.62, tokens.premium, hub, 36)

	local function clearWin()
		for i, label in labels do
			label.TextTransparency = 0
			winStrokes[i].Color, winStrokes[i].Thickness = hex(tokens.ink), 1.5
		end
	end
	local function showWin(index: number)
		for i, label in labels do
			label.TextTransparency = if i == index then 0 else 0.48
			winStrokes[i].Color = hex(if i == index then tokens.premium else tokens.ink)
			winStrokes[i].Thickness = if i == index then Theme.stroke.bold else 1.5
		end
	end

	local wheel, spinning = { root = root }, false
	function wheel.busy(): boolean
		return spinning
	end
	-- Turning the wheel by -angle puts the wedge at `angle` under the top pointer.
	local function aim(angle: number)
		spinner.Rotation = -angle
	end
	-- Spin to wedge `index` (the server's pick), then `done`; at once under reduced motion.
	function wheel.spin(index: number, done: () -> ())
		local from = -spinner.Rotation % 360
		local to = Roulette.target(from, index, n, math.random() * 2 - 1)
		if not d.motion.enabled() then
			aim(to)
			showWin(index)
			return done()
		end
		clearWin()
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
			aim(a)
			pointer.Rotation = -Roulette.flick(now - hit) -- a peg knocks the pointer
			if t >= 1 then
				stop()
				aim(to)
				pointer.Rotation, spinning, mode, flash = 0, false, "idle", 12 -- ~1.7 s of win flash
				showWin(index)
				done()
			end
		end)
	end
	return wheel
end

return SpinWheel
