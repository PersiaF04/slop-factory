--!strict
-- HatchStage (#1140): the hatch reveal's paper stage, built once on the FX layer and dressed
-- per hatch (`paint`); client/ui/HatchReveal plays shared/HatchReveal's beats on it. A turning
-- two-tint sunburst in the rarity colour, soft glow rings for rare tiers, a cut-paper egg in two
-- clipped halves with a torn zig-zag rim, then the critter (CritterView's model in `art`, or
-- its initial). A tap on the scrim or Skip skips. About 45 instances, built once and reused.
local HatchStage = {}

HatchStage.RAYS = 6 -- bars; each is two spokes of the sunburst
HatchStage.RINGS = { { 0.62, 0.55 }, { 0.82, 0.72 }, { 1.02, 0.86 } } -- size, transparency
HatchStage.TEETH = 6 -- zig-zag points along the torn rim

function HatchStage.new(env: any)
	local r, Theme = env.rbx, env.theme
	local UDim2, base, centre = r.UDim2, Theme.base, r.Vector2.new(0.5, 0.5)
	local function hex(colour: string): any
		return r.Color3.fromHex(colour)
	end
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = r.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function at(parent: any, w: number, h: number, x: number?, y: number?): any
		return new("Frame", {
			AnchorPoint = centre,
			Size = UDim2.fromScale(w, h),
			Position = UDim2.fromScale(x or 0.5, y or 0.5), -- device-check: ignore (inside the slot-placed stage)
			BackgroundTransparency = 1,
		}, parent)
	end
	local function round(gui: any)
		new("UICorner", { CornerRadius = r.UDim.new(0.5, 0) }, gui)
	end

	-- The scrim is the skip target: a full-slot button under everything (44 pt and up).
	local root = new("TextButton", { Name = "HatchReveal", Text = "", Visible = false }, env.layer)
	root.AutoButtonColor, root.BackgroundColor3, root.BackgroundTransparency =
		false, hex(base.ink), 0.35
	env.place(root)
	local stage = at(root, 0.9, 0.9, 0.5, 0.46)
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, stage)
	new("UISizeConstraint", { MaxSize = r.Vector2.new(380, 380) }, stage) -- a card, not a wall

	local glow, rings = at(stage, 1, 1), {}
	for i, ring in HatchStage.RINGS do
		rings[i] = at(glow, ring[1], ring[1])
		rings[i].BackgroundTransparency = ring[2]
		round(rings[i])
	end
	-- GuiObjects turn about their centre: each ray is a bar of two spokes, clear at both tips.
	local burst, rays = at(stage, 1.3, 1.3), {}
	local K = r.NumberSequenceKeypoint
	local fade = r.NumberSequence.new({ K.new(0, 1), K.new(0.5, 0.15), K.new(1, 1) })
	for i = 1, HatchStage.RAYS do
		rays[i] = at(burst, 0.16, 1)
		rays[i].Rotation, rays[i].BackgroundTransparency = (i - 1) * 180 / HatchStage.RAYS, 0
		new("UIGradient", { Transparency = fade, Rotation = 90 }, rays[i])
	end

	-- The egg: two halves of one paper ellipse, each clipped to its side of the seam.
	local egg = at(stage, 0.42, 0.54)
	local function half(y: number): any
		local holder = at(egg, 1, 0.5, 0.5, y)
		local clip = at(holder, 1, 1)
		clip.ClipsDescendants = true
		local shell = new("Frame", {
			Size = UDim2.fromScale(1, 2),
			Position = UDim2.fromScale(0, if y < 0.5 then 0 else -1), -- device-check: ignore (the shell's own half)
			BackgroundColor3 = hex(base.paper),
		}, clip)
		round(shell)
		new("UIStroke", { Color = hex(base.ink), Thickness = Theme.stroke.bold }, shell)
		for _, dot in { { 0.3, 0.3 }, { 0.68, 0.45 }, { 0.42, 0.7 } } do
			local speck = at(shell, 0.12, 0.08, dot[1], dot[2])
			speck.BackgroundColor3, speck.BackgroundTransparency = hex(base.kraft), 0
			round(speck)
		end
		return holder
	end
	local top, bottom = half(0.25), half(0.75)
	for i = 1, HatchStage.TEETH do -- the torn rim: paper diamonds poking up from the seam
		local tooth = at(bottom, 0.14, 0.14, (i - 0.5) / HatchStage.TEETH, 0)
		tooth.Rotation, tooth.BackgroundTransparency = 45, 0
		tooth.SizeConstraint = r.Enum.SizeConstraint.RelativeXX -- square on the egg's width
		tooth.BackgroundColor3 = hex(base.paper)
		new("UIStroke", { Color = hex(base.ink), Thickness = Theme.stroke.regular }, tooth)
	end
	local art = at(stage, 0.5, 0.5, 0.5, 0.44)
	local glyph =
		new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, art)
	glyph.FontFace, glyph.TextSize =
		Theme.font("heading", r.Font, r.Enum), Theme.size("heading") * 3
	local edge = { ApplyStrokeMode = r.Enum.ApplyStrokeMode.Contextual, Color = hex(base.ink) }
	edge.Thickness = Theme.stroke.bold
	new("UIStroke", edge, glyph)
	local function line(role: string, y: number): any
		local label = new("TextLabel", { AnchorPoint = centre, BackgroundTransparency = 1 }, stage)
		label.Size = UDim2.new(1, 0, 0, Theme.size(role, env.phone) + 8)
		label.Position = UDim2.fromScale(0.5, y) -- device-check: ignore (inside the slot-placed stage)
		label.FontFace, label.TextSize =
			Theme.font(role, r.Font, r.Enum), Theme.size(role, env.phone)
		new("UIStroke", { ApplyStrokeMode = edge.ApplyStrokeMode, Color = edge.Color }, label)
		return label
	end
	local word, name = line("heading", 0.78), line("label", 0.9)
	name.TextColor3 = hex(base.chalk)
	local grid = at(stage, 1, 0.62, 0.5, 0.42) -- the multi-hatch cells (HatchReveal fills it)
	grid.Visible = false
	local skip = new("TextButton", {
		Name = "Skip",
		AnchorPoint = r.Vector2.new(1, 0), -- top right, clear of the stage on 390 px phones
		Size = UDim2.new(0.24, 0, 0, 48), -- a 44 pt touch target at least
		Position = UDim2.new(1, -8, 0, 8), -- device-check: ignore (the scrim's corner)
		BackgroundColor3 = hex("#ff4d5e"), -- red, white letters (Persia, 12-27: the old Skip was too heavy)
		FontFace = r.Font.new(Theme.font("label", r.Font, r.Enum).Family, r.Enum.FontWeight.Medium),
		TextSize = Theme.size("label", env.phone),
		TextColor3 = r.Color3.new(1, 1, 1),
		Text = env.skipText, -- from the string table
	}, root)
	new("UICorner", { CornerRadius = r.UDim.new(0, Theme.radius.small) }, skip)
	new("UIStroke", { Color = hex(base.ink), Thickness = Theme.stroke.regular }, skip)

	local s = { root = root, stage = stage, burst = burst, glow = glow, egg = egg, top = top }
	s.bottom, s.art, s.word, s.name, s.grid, s.skip, s.glyph =
		bottom, art, word, name, grid, skip, glyph

	-- Dresses the stage for one card; the egg is whole again and the critter hidden.
	function s.paint(card: { hex: string, word: string, name: string, rare: boolean? })
		local tint, soft = hex(card.hex), hex(Theme.mix(card.hex, base.paper, 0.55))
		for i, ray in rays do
			ray.BackgroundColor3 = if i % 2 == 0 then soft else tint
		end
		for _, ring in rings do
			ring.BackgroundColor3 = tint
		end
		glow.Visible = card.rare == true
		word.Text, word.TextColor3, name.Text = card.word, tint, card.name
		top.Position, top.Rotation = UDim2.fromScale(0.5, 0.25), 0 -- device-check: ignore (the shell's home)
		bottom.Position, bottom.Rotation = UDim2.fromScale(0.5, 0.75), 0 -- device-check: ignore (the shell's home)
		egg.Visible, art.Visible, grid.Visible = true, false, false
	end

	-- The critter's initial in its colour: the art when no model shows (CritterView's fallback).
	function s.initial(label: string, colour: string)
		glyph.Text, glyph.TextColor3 = string.upper(string.sub(label, 1, 1)), hex(colour)
	end
	return table.freeze(s)
end

return table.freeze(HatchStage)
