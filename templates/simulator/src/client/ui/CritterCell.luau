--!strict
-- CritterCell (#1141, the #1131 UI contract): one critter in the inventory grid. No tile
-- box — the critter floats on the panel: a static thumbnail (letter glyph, or an image
-- when the game ships one), a tilted paper tag carrying the rarity word on its colour,
-- small equipped and favourite badges, and an outlined xN when the player owns dupes.
-- tag.frame (#1756) opts the cell into a rounded frame in the rarity's colour with a
-- gated shine sweep — off under reduced motion or Effects: Lite.
-- Breathing is a per-cell sway the caller drives on the shared cords loop, gated by
-- env.motion like the card sails, so a still grid costs nothing.
--
--   local cell, sway = CritterCell.new(env, { name = "Puff Sprite",
--     tag = { hex = "#3fbf5a", word = "Common" }, equipped = true, count = 3 })
--   cell.Parent = grid
--   table.insert(cords, sway) -- sway(t, wind) bobs the art, never the badges or hit area

local CritterCell = {}

-- Badge and count glyphs are symbols, not copy: they stay constants like Counter.ICON.
CritterCell.BADGE_EQUIP = "✓"
CritterCell.BADGE_FAV = "★"

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Enum/Font
	theme: any, -- ReplicatedStorage.Simulator.Theme (tokens, font, size, stroke, radius, textOn)
	phone: boolean?,
	on: ((node: any, event: string, fn: any) -> ())?, -- Ui.on; specs inject a recorder
	countText: string?, -- string-table format for the dupes badge (Rules.HUD_TEXT.copies)
	cue: any?, -- client/ui/RarityCue: the colour-blind pattern and icon on the tag (#1196)
	shine: ((cell: any) -> ())?, -- env.idle.shine: the soft band that sweeps the frame (#1756)
	motion: any?, -- env.motion: the shine attaches only while enabled() (Lite keeps it off)
}

export type Opts = {
	name: string,
	-- rarity colour + word (+ its cue); frame rounds the cell in that colour (#1756)
	tag: { hex: string, word: string, rarity: string?, frame: boolean? },
	equipped: boolean?,
	favourite: boolean?, -- an "invested" critter (fused or enchanted today)
	count: number?, -- copies owned; the xN outline shows from 2
	image: any?, -- a static thumbnail asset id; the letter glyph otherwise
	dim: boolean?, -- unowned or locked: the art and tag fade
	onTap: (() -> ())?,
}

-- { opts } -> the grid cell (a TextButton, square via UIAspectRatioConstraint) and its
-- sway callback `sway(t, wind)` for the shared cords loop.
function CritterCell.new(env: Env, opts: Opts): (any, (number, number) -> ())
	local rbx, Theme = env.rbx, env.theme
	local tokens = Theme.base
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)
	local Vector2 = rbx.Vector2 -- the device check reads literal 'Vector2.new'
	local function inst(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end

	local cell = inst("TextButton", {
		Name = `Cell{opts.name}`,
		Text = "",
		BackgroundTransparency = 1,
		AutoButtonColor = false,
	})
	inst("UIAspectRatioConstraint", { AspectRatio = 1 }, cell) -- square grid cells
	inst("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, cell)

	-- The rarity frame (#1756): a rounded border in the tag's colour, swept by a soft shine
	-- band while motion runs. Under Lite or reduced motion the band is never attached;
	-- IdleMotion's own check would rest it anyway.
	if opts.tag.frame then
		inst("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, cell)
		inst("UIStroke", {
			ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border,
			Color = rbx.Color3.fromHex(opts.tag.hex),
			Thickness = Theme.stroke.bold,
		}, cell)
		if env.shine and (not env.motion or env.motion.enabled()) then
			env.shine(cell)
		end
	end

	-- The floating art: sways on the wind; the badges and hit area never move.
	local art = inst("Frame", {
		Name = "Art",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, cell)
	local fade = opts.dim and 0.55 or 0
	if opts.image then
		inst("ImageLabel", {
			Name = "Image",
			Size = UDim2.fromScale(0.78, 0.62),
			AnchorPoint = rbx.Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.03), -- device-check: ignore (inside a slot-placed cell)
			BackgroundTransparency = 1,
			Image = `rbxassetid://{opts.image}`,
			ImageTransparency = fade,
		}, art)
	else
		local glyph = inst("TextLabel", {
			Name = "Glyph",
			Size = UDim2.fromScale(1, 0.62),
			Position = UDim2.fromScale(0, 0.04), -- device-check: ignore (inside a slot-placed cell)
			BackgroundTransparency = 1,
			FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
			TextSize = Theme.size("heading", env.phone) * 1.5,
			TextColor3 = rbx.Color3.fromHex(opts.tag.hex),
			TextTransparency = fade,
		}, art)
		glyph.Text = string.upper(string.sub(opts.name, 1, 1))
		inst("UIStroke", {
			ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Contextual,
			Color = rbx.Color3.fromHex(tokens.ink),
			Thickness = Theme.stroke.bold,
		}, glyph)
	end

	-- The paper tag: a tilted chip on the rarity colour, word in whichever ink reads on it.
	local tag = inst("Frame", {
		Name = "Tag",
		AnchorPoint = rbx.Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.72), -- device-check: ignore (inside a slot-placed cell)
		AutomaticSize = rbx.Enum.AutomaticSize.XY,
		BackgroundColor3 = rbx.Color3.fromHex(opts.tag.hex),
		BackgroundTransparency = fade,
		Rotation = -5,
	}, art)
	inst("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, tag)
	inst(
		"UIStroke",
		{ Color = rbx.Color3.fromHex(tokens.ink), Thickness = Theme.stroke.hairline },
		tag
	)
	inst("UIPadding", {
		PaddingLeft = rbx.UDim.new(0, 8),
		PaddingRight = rbx.UDim.new(0, 8),
		PaddingTop = rbx.UDim.new(0, 3),
		PaddingBottom = rbx.UDim.new(0, 3),
	}, tag)
	inst("TextLabel", {
		Name = "Word",
		AutomaticSize = rbx.Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = Theme.font("label", rbx.Font, rbx.Enum),
		TextSize = Theme.size("body", env.phone),
		TextColor3 = rbx.Color3.fromHex(
			-- ink or chalk, whichever reads on the rarity colour (textOn keys token names)
			if Theme.contrast(tokens.ink, opts.tag.hex)
					>= Theme.contrast(tokens.chalk, opts.tag.hex)
				then tokens.ink
				else tokens.chalk
		),
		Text = opts.tag.word,
		TextTransparency = fade,
	}, tag)
	if env.cue and opts.tag.rarity then
		env.cue.stamp(tag, opts.tag.rarity, { icon = true })
	end

	-- Small badges, top corners: equipped on the right, favourite (invested) on the left.
	local function badge(name: string, mark: string, atLeft: boolean): any
		local b = inst("TextLabel", {
			Name = name,
			AnchorPoint = rbx.Vector2.new(if atLeft then 0 else 1, 0),
			Position = if atLeft then UDim2.new(0, 4, 0, 4) else UDim2.new(1, -4, 0, 4), -- device-check: ignore (inside a slot-placed cell)
			Size = UDim2.new(0.22, 0, 0.22, 0),
			BackgroundColor3 = rbx.Color3.fromHex(tokens.ink),
			FontFace = Theme.font("label", rbx.Font, rbx.Enum),
			TextSize = Theme.size("body", env.phone),
			TextColor3 = rbx.Color3.fromHex(if atLeft then tokens.premium else tokens.buy),
			Text = mark,
		}, cell)
		inst("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, b)
		return b
	end
	badge("Equipped", CritterCell.BADGE_EQUIP, false).Visible = opts.equipped == true
	badge("Favourite", CritterCell.BADGE_FAV, true).Visible = opts.favourite == true

	-- The outlined dupe count, bottom right; hidden for a single copy.
	local count = inst("TextLabel", {
		Name = "Count",
		AnchorPoint = rbx.Vector2.new(1, 1),
		Position = UDim2.new(1, -4, 1, -2), -- device-check: ignore (inside a slot-placed cell)
		AutomaticSize = rbx.Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = Theme.font("number", rbx.Font, rbx.Enum),
		TextSize = Theme.size("label", env.phone),
		TextColor3 = rbx.Color3.fromHex(tokens.chalk),
		Visible = (opts.count or 1) > 1,
	}, cell)
	count.Text = string.format(env.countText or "x%d", opts.count or 1)
	inst("UIStroke", {
		ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Contextual,
		Color = rbx.Color3.fromHex(tokens.ink),
		Thickness = Theme.stroke.bold,
	}, count)

	-- Ui.on convention: specs inject env.on; at runtime the button's Activated signal.
	if opts.onTap then
		local connect = env.on
			or function(node: any, event: string, fn: any)
				node[event]:Connect(fn)
			end
		connect(cell, "Activated", opts.onTap)
	end

	-- A phase from the name keeps the grid's bob out of lockstep; amplitude stays ~2 degrees
	-- so cells breathe without layout shift (rotation only, never position).
	local phase = 0
	for i = 1, #opts.name do
		phase += string.byte(opts.name, i)
	end
	return cell,
		function(t: number, wind: number)
			art.Rotation = math.sin(t * 1.7 + phase) * 2.2 * wind
		end
end

return table.freeze(CritterCell)
