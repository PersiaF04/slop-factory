--!strict
-- GateCard (#1193, part of #1175): one zone gate's paper card for this player, a BillboardGui
-- over the gate's keystone. A cream ticket with an ink edge, a ribbon in the zone's hue with
-- the zone's name, the price beside a drawn padlock (a rounded shackle over a gold body, no
-- image) and the line saying what is still needed, green when it can be bought and red when
-- not. With it come the gate's prompt (E, ButtonX or a tap) and a confetti emitter for the
-- unlock burst. Built once per pooled set and redrawn in place. `rbx` holds the engine types.
local GateCard = {}

GateCard.SIZE = { phone = { 190, 92 }, default = { 240, 112 } } -- screen px, any distance
GateCard.SEEN = 90 -- studs: past this the card stops drawing (low-end devices)
GateCard.SPARK = "rbxasset://textures/particles/sparkles_main.dds" -- engine-bundled

function GateCard.new(rbx: any, theme: any, phone: boolean, parent: any): any
	local base, U2, hex = theme.base, rbx.UDim2.fromScale, rbx.Color3.fromHex -- device-check: ignore (card helpers)
	local function make(class: string, props: { [string]: any }, into: any): any
		local i = rbx.Instance.new(class)
		for k, v in props do
			i[k] = v
		end
		i.Parent = into
		return i
	end
	local function round(into: any, px: number, stroke: number?)
		make("UICorner", { CornerRadius = rbx.UDim.new(0, px) }, into)
		if stroke then
			make("UIStroke", { Color = hex(base.ink), Thickness = stroke }, into)
		end
	end
	local function label(into: any, role: string, y: number, h: number): any
		return make("TextLabel", {
			Name = role,
			BackgroundTransparency = 1,
			Position = U2(0.06, y), -- device-check: ignore (inside a BillboardGui)
			Size = U2(0.88, h),
			FontFace = theme.font(role, rbx.Font, rbx.Enum),
			TextSize = theme.size(role, phone),
			TextColor3 = hex(base.ink),
			TextTruncate = rbx.Enum.TextTruncate.AtEnd,
		}, into)
	end
	local px: { number } = if phone then GateCard.SIZE.phone else GateCard.SIZE.default
	local card = make("BillboardGui", {
		Name = "GateCard",
		Size = rbx.UDim2.fromOffset(px[1], px[2]), -- device-check: ignore (world UI: a BillboardGui)
		StudsOffset = rbx.Vector3.new(0, 3.5, 0),
		LightInfluence = 0,
		MaxDistance = GateCard.SEEN,
		ResetOnSpawn = false,
		Enabled = false,
	}, parent)
	local paper = make("Frame", { Size = U2(1, 1), BackgroundColor3 = hex(base.paper) }, card)
	round(paper, theme.radius.small, theme.stroke.regular)
	local ribbon = make("Frame", { Size = U2(1, 0.42), BorderSizePixel = 0 }, paper)
	round(ribbon, theme.radius.small)
	local title = label(ribbon, "heading", 0, 1)
	title.TextColor3 = hex(base.chalk)
	local lock = make("Frame", {
		BackgroundTransparency = 1,
		Position = U2(0.06, 0.48), -- device-check: ignore (inside a BillboardGui)
		Size = U2(0.08, 0.22),
		SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY,
	}, paper)
	local shackle = make("Frame", {
		BackgroundTransparency = 1,
		Position = U2(0.18, -0.25), -- device-check: ignore (inside a BillboardGui)
		Size = U2(0.64, 0.7),
	}, lock)
	make("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, shackle)
	make("UIStroke", { Color = hex(base.ink), Thickness = theme.stroke.bold }, shackle)
	local body = make("Frame", {
		Position = U2(0, 0.35), -- device-check: ignore (inside a BillboardGui)
		Size = U2(1, 0.65),
		BackgroundColor3 = hex(base.premium),
	}, lock)
	round(body, 3, theme.stroke.regular)
	local spark = make("ParticleEmitter", {
		Texture = GateCard.SPARK,
		Rate = 0,
		Lifetime = rbx.NumberRange.new(0.6, 1),
		Speed = rbx.NumberRange.new(10, 16),
		SpreadAngle = rbx.Vector2.new(70, 70),
		Drag = 3,
		Acceleration = rbx.Vector3.new(0, -12, 0),
		Size = rbx.NumberSequence.new(0.6, 0.2),
		Transparency = rbx.NumberSequence.new(0, 1),
	}, nil)
	local prompt = make("ProximityPrompt", {
		KeyboardKeyCode = rbx.Enum.KeyCode.E,
		GamepadKeyCode = rbx.Enum.KeyCode.ButtonX,
		MaxActivationDistance = 14,
		RequiresLineOfSight = false,
	}, nil)
	return {
		card = card,
		paper = paper,
		ribbon = ribbon,
		title = title,
		price = label(paper, "number", 0.44, 0.3),
		needs = label(paper, "body", 0.72, 0.26),
		lock = lock,
		prompt = prompt,
		spark = spark,
	}
end

-- Redraws `set` from ZoneGates.card's `c` for a gate in `state`, its ribbon in `hue`.
function GateCard.show(rbx: any, theme: any, set: any, c: any, state: string, hue: string)
	local base, hex, U2 = theme.base, rbx.Color3.fromHex, rbx.UDim2.fromScale -- device-check: ignore (card helpers)
	local ribbon = theme.legible(hue, base.chalk) -- the chalk name always reads on it
	set.ribbon.BackgroundColor3 = hex(ribbon)
	set.spark.Color = rbx.ColorSequence.new(hex(ribbon), hex(base.premium))
	set.title.Text, set.price.Text, set.needs.Text = c.title, c.price, c.needs or ""
	set.needs.TextColor3 = hex(if state == "ready" then base.buy else base.close)
	set.lock.Visible = c.locked
	local inset = if c.locked then 0.18 else 0.06 -- the price steps right of the padlock
	set.price.Position = U2(inset, 0.44) -- device-check: ignore (inside a BillboardGui)
	set.price.Size = U2(0.94 - inset, 0.3)
	set.prompt.ActionText, set.prompt.ObjectText = c.action, c.title
	set.prompt.HoldDuration = if c.locked then 0.4 else 0 -- a buy takes a deliberate hold
end

return GateCard
