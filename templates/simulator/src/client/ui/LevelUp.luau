--!strict
-- LevelUp card (#1185, part of #1175): the level-up moment on the #1133 FX layer. A gold
-- paper badge pops in and spins, an accent ribbon unfurls with the new level, pooled paper
-- confetti bursts from the badge and the reward chips land one by one; under 2 s, then it
-- folds away. Tap it, or press Return / B, to skip. Gated motion (reduced motion or Lite)
-- shows the same card still. Built once and reused: confetti comes from env.fx, nothing is
-- created per play. The server already granted the level; this only shows it.
--
--   local card = LevelUpCard.new(env, { theme = Tokens, rules = LevelUp, phone = phone })
--   card.root.Parent = layers.get("FX"); Fit.apply(card.root, Slots.levelUp)
--   card.play(LevelUp.plan({ ... }), bindSkip)        -- a newer play retargets the card
local LevelUpCard = {}

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Font/Enum
	motion: any, -- env.motion
	fx: any, -- env.fx: confetti flecks are its pooled images
	delay: (number, () -> ()) -> (), -- task.delay
	connect: (button: any, fn: () -> ()) -> (), -- button.Activated:Connect (a spec fakes it)
}

function LevelUpCard.new(env: Env, o: { theme: any, rules: any, phone: boolean?, tokens: any? })
	local rbx, motion, Theme, rules = env.rbx, env.motion, o.theme, o.rules
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
	local t = o.tokens or Theme.base
	local function new(class: string, parent: any, props: { [string]: any }): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function outline(parent: any, thickness: number)
		new("UIStroke", parent, { Color = rbx.Color3.fromHex(t.ink), Thickness = thickness })
	end
	local function round(parent: any, r: any)
		new("UICorner", parent, { CornerRadius = r })
	end
	-- Display type is chalk in a thick ink outline (the Counter look); body type sits plain.
	local function text(parent: any, role: string, colour: string, order: number): any
		local label = new("TextLabel", parent, {
			BackgroundTransparency = 1,
			AutomaticSize = rbx.Enum.AutomaticSize.XY,
			FontFace = Theme.font(role, rbx.Font, rbx.Enum),
			TextSize = Theme.size(role, o.phone),
			TextColor3 = rbx.Color3.fromHex(colour),
			LayoutOrder = order,
		})
		if colour == t.chalk or colour == t.premium then
			outline(label, Theme.stroke.bold)
		end
		return label
	end

	-- The whole card is the skip target: an ImageButton (no stray text) over the slot.
	local root = new("ImageButton", nil, {
		Name = "LevelUp",
		BackgroundTransparency = 1,
		ImageTransparency = 1,
		AutoButtonColor = false,
		Visible = false,
	})
	new("UISizeConstraint", root, { MinSize = Vector2.new(44, 44) }) -- a 44 pt tap to skip
	new("UIListLayout", root, {
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
		Padding = rbx.UDim.new(0, 4),
	})
	local kicker = text(root, "label", t.premium, 1)
	-- The badge: a gold paper disc with a bold ink rim, the level in display type.
	local badge = new("Frame", root, {
		Size = UDim2.fromScale(0.34, 0.34), -- a square a third of the card's height
		SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = rbx.Color3.fromHex(t.premium),
		LayoutOrder = 2,
	})
	round(badge, rbx.UDim.new(0.5, 0))
	outline(badge, Theme.stroke.bold)
	local number = text(badge, "heading", t.chalk, 1)
	number.AutomaticSize, number.Size = rbx.Enum.AutomaticSize.None, UDim2.fromScale(1, 1)
	-- The ribbon: a clip whose width unfurls, holding the accent band and its text.
	local clip = new("Frame", root, {
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Size = UDim2.fromScale(0.9, 0.2), -- the band, 0.9 of the card wide
		LayoutOrder = 3,
	})
	local band = new("Frame", clip, { -- inset so the clip never cuts its ink outline
		BackgroundColor3 = rbx.Color3.fromHex(t.accent),
		Size = UDim2.new(1, -8, 1, -8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (centred in its clip)
	})
	round(band, rbx.UDim.new(0, Theme.radius.small))
	outline(band, Theme.stroke.regular)
	local ribbon = text(band, "heading", t.chalk, 1)
	ribbon.AutomaticSize, ribbon.Size = rbx.Enum.AutomaticSize.None, UDim2.fromScale(1, 1)
	local chips = {}
	for i = 1, 2 do
		local chip = text(root, "label", Theme.textOn(t, "paper"), 3 + i)
		chip.BackgroundTransparency, chip.BackgroundColor3 = 0, rbx.Color3.fromHex(t.paper)
		round(chip, rbx.UDim.new(0, Theme.radius.small))
		new("UIPadding", chip, {
			PaddingLeft = rbx.UDim.new(0, 10),
			PaddingRight = rbx.UDim.new(0, 10),
		})
		new("UIStroke", chip, { -- the kraft edge of a paper tag
			ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border,
			Color = rbx.Color3.fromHex(t.kraft),
			Thickness = Theme.stroke.regular,
		})
		chips[i] = chip
	end
	local HUES = { t.accent, t.premium, t.buy, t.sky, t.close, t.skyDeep }
	local gen, confetti, unbind = 0, {} :: { any }, nil :: (() -> ())?
	local card = { root = root }
	-- Fill the card from a LevelUp.plan: the level, its ribbon, the kicker and the chips.
	function card.show(plan: any)
		kicker.Text, kicker.Visible = plan.kicker or "", plan.kicker ~= nil
		number.Text, ribbon.Text = tostring(plan.level), plan.ribbon
		for i, chip in chips do
			chip.Text, chip.Visible = plan.chips[i] or "", plan.chips[i] ~= nil
		end
		root.Visible = true
	end
	local function at(seconds: number, fn: () -> ()) -- a beat that a newer play or skip cancels
		local mine = gen
		env.delay(seconds, function()
			if gen == mine then
				fn()
			end
		end)
	end
	function card.skip()
		gen += 1
		for _, piece in confetti do
			piece.Rotation = 0 -- the image pool also serves coins, which never set it
			env.fx.release(piece)
		end
		table.clear(confetti)
		root.Visible = false
		if unbind then
			unbind()
			unbind = nil
		end
	end
	-- Paper flecks burst out from behind the badge, spin and fade, back to the pool on skip.
	local function burst(n: number)
		for i = 1, n do
			local piece = env.fx.lease("image")
			if not piece then
				break
			end
			table.insert(confetti, piece)
			piece.Image, piece.ImageTransparency, piece.BackgroundTransparency = "", 1, 0
			piece.BackgroundColor3 = rbx.Color3.fromHex(HUES[(i - 1) % #HUES + 1])
			piece.AnchorPoint, piece.Rotation = Vector2.new(0.5, 0.5), math.random() * 360
			piece.Size = UDim2.fromScale(0.18, 0.11) -- a fleck, sized to the badge
			piece.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (the badge centre)
			piece.ZIndex, piece.Parent = 0, badge -- behind the number
			local a = 2 * math.pi * (i + math.random() * 0.5) / n
			local x, y = 0.5 + math.cos(a) * 1.6, 0.5 + math.sin(a) * 1.3
			motion.tween(piece, "scatter", {
				Position = UDim2.fromScale(x, y), -- device-check: ignore (a fleck's flight point)
				Rotation = piece.Rotation + 180,
			})
		end
		at(rules.BEATS.chips - rules.BEATS.confetti, function()
			for _, piece in confetti do
				motion.tween(piece, "fade", { BackgroundTransparency = 1 })
			end
		end)
	end

	-- Badge pop and spin, ribbon unfurl, confetti, chips one by one, fold; gated: still, held.
	function card.play(plan: any, bindSkip: ((() -> ()) -> () -> ())?)
		card.skip() -- a newer climb restarts the card on the newest level
		card.show(plan)
		local live, B = motion.enabled(), rules.BEATS
		for _, chip in chips do
			motion.scaleOf(chip).Scale = if live then 0 else 1
		end
		clip.Size = UDim2.fromScale(if live then 0 else 0.9, 0.2)
		motion.scaleOf(badge).Scale = if live then 0.3 else 1
		badge.Rotation = if live then -180 * plan.spins else 0
		motion.scaleOf(root).Scale = 1
		unbind = bindSkip and bindSkip(card.skip)
		motion.tween(motion.scaleOf(badge), "open", { Scale = 1 })
		motion.tween(badge, "open", { Rotation = 0 })
		at(B.ribbon, function()
			motion.tween(clip, "scatter", { Size = UDim2.fromScale(0.9, 0.2) })
		end)
		if live then
			at(B.confetti, function()
				burst(plan.confetti)
			end)
		end
		for i, chip in chips do
			at(B.chips + (i - 1) * B.chipStep, function()
				motion.tween(motion.scaleOf(chip), "open", { Scale = 1 })
			end)
		end
		at(if live then B.out else rules.STILL_HOLD, function()
			local mine = gen
			motion.close(root, function()
				if gen == mine then -- a newer climb during the fold keeps its card
					card.skip()
				end
			end)
		end)
	end

	env.connect(root, card.skip)
	return card
end

return table.freeze(LevelUpCard)
