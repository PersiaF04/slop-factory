--!strict
-- DiveBand (#1756 V3, #1842): the flare-band guide — a slim altitude strip on the right
-- edge while the kite drops. The pad sits at the strip's foot and the drop's top at its
-- head; `spec.flare.good` and `.perfect` paint as zones on it, an ink marker rides the
-- kite's height over the pad with the altitude readout beside it, the perfect zone
-- lights while the kite is inside it and pulses once on the way in (DiveFlare's own
-- cue lights the button). Theme tokens only.
--
--   band.show(drop?)       -- a dive starts; a drop above spec.height raises the top
--   band.step(height)      -- a frame: "perfect" | "good" | nil for DiveFlare.cue
--   band.hide()            -- touchdown or render(nil)

local DiveBand = {}

DiveBand.TEXT = table.freeze({
	alt = "%d",
})
DiveBand.OFF, DiveBand.ON = 0.7, 0 -- the flare window's fill: dark outside, lit inside

function DiveBand.new(d: any)
	local rbx, Theme, spec, text = d.rbx, d.theme, d.spec, DiveBand.TEXT
	local t, UDim2, Vector2 = Theme.base, rbx.UDim2, rbx.Vector2 -- device-check: ignore (art inside the slot)
	local phone = if type(d.phone) == "function" then d.phone() else d.phone == true
	local top = spec.height -- studs: where the drop starts; a higher site raises it on show()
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

	local strip = new("Frame", {
		Name = "DiveBand",
		Visible = false,
		BackgroundColor3 = hex("paper"),
		BackgroundTransparency = 0,
	})
	d.fit(strip, d.slots.diveBand)
	strip.Parent = d.layer("Game")
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, strip)
	local function zone(name: string, fill: string, clear: number): any
		return new("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = hex(fill),
			BackgroundTransparency = clear,
		}, strip)
	end
	local perfect = zone("Perfect", "premium", DiveBand.OFF)
	local good = zone("Good", "accent", 0.55)
	-- A height band in studs over the pad → a zone on the strip (top edge + share).
	local function layout()
		for _, pair in { { perfect, spec.flare.perfect }, { good, spec.flare.good } } do
			local frame, band = pair[1], pair[2]
			frame.Position = UDim2.fromScale(0.5, 1 - band[2] / top) -- device-check: ignore (the band inside the strip)
			frame.Size = UDim2.fromScale(1, (band[2] - band[1]) / top)
		end
	end
	layout()
	local marker = new("Frame", { -- the kite's height marker, a notch off the strip
		Name = "Marker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(1.6, 0.015),
		BackgroundColor3 = hex("ink"),
	}, strip)
	new("Frame", { -- the pad dot at the strip's foot
		Name = "Pad",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1), -- device-check: ignore (the pad at the strip's foot)
		Size = UDim2.fromScale(1.6, 0.015),
		BackgroundColor3 = hex("accent"),
	}, strip)
	local alt = new("TextLabel", { -- the altitude readout, riding the marker
		Name = "Alt",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(0, -6, 0.5, 0), -- device-check: ignore (the readout rides the marker)
		Size = UDim2.fromScale(3.6, 0.055),
		BackgroundTransparency = 1,
		TextColor3 = hex("ink"),
		TextStrokeTransparency = 1,
	}, strip)
	alt.FontFace, alt.TextSize = Theme.font("label", rbx.Font, rbx.Enum), Theme.size("label", phone)
	new("UITextSizeConstraint", { MinTextSize = 14 }, alt)

	local api, inside = {}, false
	function api.show(drop: number?)
		top = math.max(spec.height, drop or 0)
		layout()
		perfect.BackgroundTransparency = DiveBand.OFF
		strip.Visible, inside = true, false
	end
	function api.hide()
		strip.Visible = false
	end
	-- A frame: move the marker and its readout, light the window, pulse on entering it.
	function api.step(h: number): string?
		local y = 1 - math.clamp(h / top, 0, 1)
		marker.Position = UDim2.fromScale(0.5, y) -- device-check: ignore (the marker rides the strip)
		alt.Position = UDim2.new(0, -6, y, 0) -- device-check: ignore (the readout rides the marker)
		alt.Text = string.format(text.alt, math.floor(h + 0.5))
		local now = h >= spec.flare.perfect[1] and h <= spec.flare.perfect[2]
		perfect.BackgroundTransparency = if now then DiveBand.ON else DiveBand.OFF
		if now and not inside then
			d.motion.scale(perfect, "pulse")
		end
		inside = now
		if now then
			return "perfect"
		elseif h >= spec.flare.good[1] and h <= spec.flare.good[2] then
			return "good"
		end
		return nil
	end
	return api
end

return DiveBand
