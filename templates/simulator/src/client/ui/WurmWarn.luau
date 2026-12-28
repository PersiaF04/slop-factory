--!strict
-- The Mega-Wurm's breach warnings (#1861 W2): while the head's path says it's about to break
-- the dunes near you, a dust arc rides that screen edge and a "BREACH!" chip counts the
-- plume down. Every breach whose tell has started fires the injected `plume` once (the
-- world dust is a client effect; WurmView owns the real one). Nothing mounts it yet.
local WurmWarn = {}

WurmWarn.TEXT = table.freeze({
	breach = "BREACH! %ds",
})

function WurmWarn.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	-- A full-screen transparent host so the arc can hug either edge.
	local root = new("Frame", {
		Name = "WurmWarn",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, d.layer)
	local arc = new("Frame", { -- the dust arc riding the screen edge the breach will hit
		Name = "Arc",
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromScale(0.06, 0.6),
		Position = UDim2.fromScale(0, 0.5), -- device-check: ignore (rides the screen edge)
		BackgroundColor3 = hex(tokens.paper),
		BackgroundTransparency = 0.15,
	}, root)
	new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, arc)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, arc)
	-- The countdown chip: a kraft pill on the paper card line, house style.
	local chip =
		new("Frame", { Name = "Chip", BackgroundColor3 = hex(tokens.kraft), Visible = false }, root)
	d.Fit.apply(chip, d.slot)
	new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, chip)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, chip)
	local words = new("TextLabel", {
		Name = "Text",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Theme.font("label", rbx.Font, rbx.Enum),
		TextSize = Theme.size("label", d.phone),
		TextColor3 = hex(Theme.textOn(tokens, "kraft")),
	}, chip)

	local api = { root = root }
	local seen = {} -- breaches whose plume already fired, keyed by `at`
	local reach = 4 * d.fight.BREACH_RADIUS ^ 2 -- BREACH_RADIUS * 2, squared
	function api.render(v: any)
		if v == nil then
			root.Visible, chip.Visible = false, false
			return
		end
		local now = v.now
		local next -- the soonest telling breach in reach of the glider
		local me = d.me()
		for _, b in d.fight.breaches(d.head, now, now + d.fight.TELL + 1) do
			local key = math.floor(b.at * 10 + 0.5) -- `at` drifts by float eps between renders
			if b.tell <= now and not seen[key] then -- the tell just started: its plume fires
				seen[key] = true
				if d.plume then
					d.plume(b.x, b.z, b.at)
				end
			end
			local close = (b.x - me.x) ^ 2 + (b.z - me.z) ^ 2 <= reach
			if b.tell <= now and now < b.at and close then
				next = if next and next.at < b.at then next else b
			end
		end
		if next == nil then
			root.Visible, chip.Visible = false, false
			return
		end
		root.Visible, chip.Visible = true, true
		local right = next.x >= me.x -- the dust arc rides the edge the breach is on
		arc.AnchorPoint = Vector2.new(if right then 1 else 0, 0.5)
		arc.Position = UDim2.fromScale(if right then 1 else 0, 0.5) -- device-check: ignore (rides the screen edge)
		words.Text = string.format(WurmWarn.TEXT.breach, math.ceil(next.at - now))
	end
	return api
end

return WurmWarn
