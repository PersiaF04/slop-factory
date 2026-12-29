--!strict
-- DiveBand (#1756 V3, #1842): the flare-band guide — a slim altitude strip on the right
-- edge while the kite drops. The pad sits at the strip's foot and the drop's top at its
-- head; `spec.flare.good` and `.perfect` paint as zones on it, an ink marker rides the
-- kite's height over the pad, and the perfect zone pulses once when the kite enters it
-- (DiveFlare's own cue lights the button). Theme tokens only.
--
--   band.show()            -- a dive starts
--   band.step(height)      -- a frame: "perfect" | "good" | nil for DiveFlare.cue
--   band.hide()            -- touchdown or render(nil)

local DiveBand = {}

function DiveBand.new(d: any)
	local rbx, Theme, spec = d.rbx, d.theme, d.spec
	local t, UDim2, Vector2 = Theme.base, rbx.UDim2, rbx.Vector2 -- device-check: ignore (art inside the slot)
	local top = spec.height -- studs: where the drop starts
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
	-- A height band in studs over the pad → a zone on the strip (top edge + share).
	local function zone(name: string, band: { number }, fill: string, clear: number): any
		return new("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 1 - band[2] / top), -- device-check: ignore (the band inside the strip)
			Size = UDim2.fromScale(1, (band[2] - band[1]) / top),
			BackgroundColor3 = hex(fill),
			BackgroundTransparency = clear,
		}, strip)
	end
	local perfect = zone("Perfect", spec.flare.perfect, "premium", 0.2)
	zone("Good", spec.flare.good, "accent", 0.55)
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

	local api, inside = {}, false
	function api.show()
		strip.Visible, inside = true, false
	end
	function api.hide()
		strip.Visible = false
	end
	-- A frame: move the marker, pulse on entering the perfect band, report the band.
	function api.step(h: number): string?
		marker.Position = UDim2.fromScale(0.5, 1 - math.clamp(h / top, 0, 1)) -- device-check: ignore (the marker rides the strip)
		local now = h >= spec.flare.perfect[1] and h <= spec.flare.perfect[2]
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
