--!strict
-- RaceBoost (#1756 R3, #1853, relayout #1862): the main touch action bottom-right on
-- the arc off the jump button — a round BOOST with the gust meter as a ring of ticks
-- around it, not a separate box. Rings pop a "+", "SLIPSTREAM" lights at DRAFT_AFTER,
-- and non-touch screens get the key glyph under it.
local RaceBoost = {}

RaceBoost.TEXT = table.freeze({
	boost = "BOOST",
	pop = "+",
	slip = "SLIPSTREAM",
	key = "SPACE",
	pad = "A",
})
RaceBoost.SIZE = 56 -- px: ~0.15 vh on a 375-tall phone, the main action's share
RaceBoost.TICKS = 12 -- the meter ring's dots

function RaceBoost.new(d: any)
	local rbx, Theme, S, text = d.rbx, d.theme, d.S, RaceBoost.TEXT
	local t, UDim2, Vector2 = Theme.base, rbx.UDim2, rbx.Vector2 -- device-check: ignore (the arc is px art)
	local function hex(k: string): any
		return rbx.Color3.fromHex(t[k])
	end
	local function new(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local function label(class: string, parent: any, props: { [string]: any }, role: string?): any
		local l = new(class, props, parent)
		l.BackgroundTransparency = props.BackgroundTransparency or 1
		l.TextStrokeTransparency, l.TextColor3 = 1, props.TextColor3 or hex("ink")
		l.FontFace = Theme.font(role or "label", rbx.Font, rbx.Enum)
		l.TextSize = Theme.size(role or "label", d.phone)
		new("UITextSizeConstraint", { MinTextSize = 14 }, l)
		return l
	end

	-- A passive box centred on the button's spot — on the arc left-above the 70 px jump
	-- button, so the button's face and every tick stay out of its 95x90 keep box.
	local box = new("Frame", {
		Name = "RaceBoost",
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(120, 120), -- device-check: ignore (the arc spot is Offset px)
		Position = UDim2.new(1, -150, 1, -105), -- device-check: ignore (relative to the jump button)
		BackgroundTransparency = 1,
	})
	local panels = d.layer("Panels") -- the HUD layer hides for the run (#1862)
	box.Parent = panels
	-- Place and size off the LIVE jump button (#1902 R7/R16): the face is 0.75x
	-- it — 90 px on the 120 px iPad layout, ~52 px on a 70 px phone — on its
	-- arc's left-above spot wherever the layout puts it. A stale px spot went
	-- off-screen at x=851 on a 705-wide phone, so every probe re-derives it.
	-- No jump (keyboard/gamepad, or the TouchGui mid-rebuild) falls back to the
	-- scale-anchored arc spot.
	local boxScale = new("UIScale", { Name = "Scale", Scale = 1 }, box)
	-- The box stays in OUR ScreenGui — never inside the TouchGui, which Roblox owns
	-- and tears down on device/input switches. place() converts the jump's screen
	-- spot into the layer's px space (the layer's AbsolutePosition carries the
	-- GuiInset/ScreenInsets correction) and watches the jump's rect, reconnecting
	-- each time the rebuilt TouchGui hands back a different button (#1902 R16).
	local watch: any = nil
	local function place()
		local jump = if d.jump then d.jump() else nil
		if jump ~= (watch and watch.jump) then
			if watch then
				watch.a:Disconnect()
				watch.b:Disconnect()
			end
			watch = nil
			if jump and (jump :: any).GetPropertyChangedSignal then
				watch = {
					jump = jump,
					a = jump:GetPropertyChangedSignal("AbsolutePosition"):Connect(place),
					b = jump:GetPropertyChangedSignal("AbsoluteSize"):Connect(place),
				}
			end
		end
		if jump and jump.Visible then
			local lp = (panels :: any).AbsolutePosition or Vector2.zero
			local px = math.max(44, jump.AbsoluteSize.X * 0.75)
			boxScale.Scale = px / RaceBoost.SIZE
			box.Position =
				UDim2.fromOffset( -- device-check: ignore (the jump's spot in our layer's space)
					jump.AbsolutePosition.X - lp.X - px * 0.5 - 8,
					jump.AbsolutePosition.Y - lp.Y - px * 0.25
				)
		else
			boxScale.Scale = 1
			box.Position = UDim2.new(1, -150, 1, -105) -- device-check: ignore (the fixed arc spot)
		end
	end
	-- Re-place the moment the viewport or input flips — a live device switch can
	-- rebuild the TouchGui, and the camera itself, between steps (#1902 R16).
	local w: any = workspace
	local function watchCamera()
		local cam = w and w.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(place)
		end
	end
	watchCamera()
	if w then
		w:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	end
	local boost = label("TextButton", box, {
		Name = "Boost",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(RaceBoost.SIZE, RaceBoost.SIZE), -- device-check: ignore (the 0.15 vh face)
		Position = UDim2.fromOffset(60, 60), -- device-check: ignore (the ring's centre)
		Text = text.boost,
		AutoButtonColor = false,
		BackgroundColor3 = hex("accent"),
		BackgroundTransparency = 0,
		TextColor3 = hex("chalk"), -- white on accent, outlined like the action tiles
	}, "heading")
	new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, boost) -- the round button
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.bold }, boost)
	local floor = rbx.Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = Vector2.new(44, 44), boost
	-- The gust meter is a ring of ticks around the button; tick N lights at N/12 full,
	-- and the one at BOOST.cost wears a paper marker — a burst is affordable past it.
	local ticks = {}
	for i = 1, RaceBoost.TICKS do
		local a = (i - 1) / RaceBoost.TICKS * math.pi * 2 - math.pi / 2
		local isCost = i == math.ceil(S.BOOST.cost * RaceBoost.TICKS)
		local tick = new("Frame", {
			Name = `Tick{i}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(if isCost then 8 else 6, if isCost then 8 else 6), -- device-check: ignore (a ring tick)
			Position = UDim2.fromOffset(60 + math.cos(a) * 36, 60 + math.sin(a) * 36), -- device-check: ignore (on the ring)
			BackgroundColor3 = hex(if isCost then "paper" else "accent"),
			BackgroundTransparency = 0.8,
		}, box)
		new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, tick)
		new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.hairline }, tick)
		ticks[i] = tick
	end
	local pop = label("TextLabel", box, {
		Name = "Pop",
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(24, 24), -- device-check: ignore (the "+" over the ring)
		Position = UDim2.fromOffset(60, 26), -- device-check: ignore (over the ring's top)
		TextColor3 = hex("premium"),
		Text = text.pop,
	}, "number")
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, pop)
	local slip = label("TextLabel", box, {
		Name = "Slip",
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(96, 18), -- device-check: ignore (the chip over the button)
		Position = UDim2.fromOffset(60, -10), -- device-check: ignore (above the ring)
		Text = text.slip,
		BackgroundColor3 = hex("kraft"),
		BackgroundTransparency = 0,
		TextColor3 = hex("chalk"),
	})
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, slip)
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, slip)
	-- The bound key under the button on desktop and gamepad; touch taps the button.
	-- d.glyphShown() reads PreferredInput LIVE — it can flip after boot (#1902 R6).
	local function glyphOn(): boolean
		return if d.glyphShown then d.glyphShown() else not d.touch
	end
	local glyph = label("TextLabel", box, {
		Name = "Glyph",
		Visible = glyphOn(),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(60, 16), -- device-check: ignore (the key chip)
		Position = UDim2.fromOffset(60, 100), -- device-check: ignore (under the ring)
		Text = if d.gamepad then text.pad else text.key,
		TextColor3 = hex("chalk"),
	})
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, glyph)
	-- PreferredInput flips when the real input lands: hide the glyph the moment it does.
	if d.onGlyph then
		(d.onGlyph :: any):Connect(function()
			glyph.Visible = glyphOn()
			place() -- the TouchGui/jump can appear or vanish on the flip (#1902 R16)
		end)
	end

	local popGen, lit, drafting = 0, 0, false
	local api = {}
	function api.hide()
		box.Visible = false
	end
	-- render({ meter, drafted }): the ring fill, the dim under cost, the chip. nil hides.
	function api.render(state: any)
		place()
		if state == nil then
			return api.hide()
		end
		box.Visible = true
		local m = math.clamp(state.meter or 0, 0, 1)
		lit = math.ceil(m * RaceBoost.TICKS) -- the cost tick lights when a burst is affordable
		for i, tick in ticks do
			tick.BackgroundTransparency = if i <= lit then 0 else 0.8
		end
		local afford = m >= S.BOOST.cost
		boost.TextTransparency = if afford then 0 else 0.4
		boost.BackgroundTransparency = if afford then 0 else 0.35
		slip.Visible = (state.drafted or 0) >= S.DRAFT_AFTER
		drafting = (state.drafted or 0) > 0
		glyph.Visible = glyphOn() -- PreferredInput can flip mid-run (#1902 R6)
	end
	function api.step(clock: number) -- drafting streams the lit ticks
		place() -- the jump's spot can move on a rotate mid-race (#1902 R7)
		if drafting and lit > 0 then
			local pulse = 0.25 + 0.35 * math.abs(math.sin(clock * 7))
			for i = 1, lit do
				ticks[i].BackgroundTransparency = pulse
			end
		end
	end
	function api.ring() -- a boost ring ticks the meter; the "+" pops over it
		pop.Visible, popGen = true, popGen + 1
		d.motion.scale(pop, "pulse")
		local gen = popGen
		d.delay(0.7, function()
			if popGen == gen then
				pop.Visible = false
			end
		end)
	end
	boost.Activated:Connect(d.boost)
	return api
end

return RaceBoost
