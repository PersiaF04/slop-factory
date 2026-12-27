--!strict
-- Shop item cards (#1176): an itemRow from init.client.luau dressed as a cut-paper card — a
-- paper face with an ink edge and a hue spine, the ShopArt icon on a disc over a kraft shadow,
-- the name and effect line in Theme type, and the price on a torn-paper ribbon whose colour
-- says the state (affordable, short with a save-up strip, locked, owned). Display only: the
-- server decides every purchase.
--
--   local cards = ShopCard.new(env, { tokens = Tokens, art = ShopArt, rules = ShopTabs, Font = Font,
--     phone = small, tear = PaperCraft.tear, abbreviate = Rules.abbreviate, shop = env.shop,
--     on = on, now = os.clock })
--   cards.dress(item, "zone")                              -- item = itemRow's { row, name, what, buy, hue }
--   item.card({ cost = 500, have = 120 })                  -- "Need 380" on kraft, a quarter saved
--   item.card({ cost = 500, have = 0, owned = true }, Rules.HUD_TEXT.go)
--   cards.spent(counterPill)                               -- a balance dropped: the fly-out

local ShopCard = {}

ShopCard.HEIGHT = 116 -- px: name, effect line, then a 46 px ribbon
ShopCard.ICON = 88 -- px square of the icon disc
ShopCard.CONFIRM = 2 -- s after a buy tap that a balance drop counts as that purchase
ShopCard.RIBBON = table.freeze({
	affordable = "buy",
	short = "kraft",
	locked = "ink",
	owned = "skyDeep",
})

function ShopCard.new(env: any, o: any)
	local r, motion, tk = env.rbx, env.motion, o.tokens
	local UDim2, UDim = r.UDim2, r.UDim
	local function hex(role: string)
		return r.Color3.fromHex(tk.base[role])
	end
	local function make(class: string, props: { [string]: any }, parent: any): any
		local node = r.Instance.new(class)
		for k, v in props do
			node[k] = v
		end
		node.Parent = parent
		return node
	end
	local function plain(label: any, role: string)
		label.TextScaled, label.TextTruncate = false, r.Enum.TextTruncate.AtEnd
		label.FontFace, label.TextSize = tk.font(role, o.Font, r.Enum), tk.size(role, o.phone)
		label.TextColor3 = r.Color3.fromHex(tk.textOn(tk.base, "paper"))
		for _, s in label:GetChildren() do -- Ui.ink's outline is for text on colour, not paper
			if s:IsA("UIStroke") then
				s.Enabled = false
			end
		end
	end
	local kit = {}
	local pending: any = nil -- the card last tapped while affordable, until the server answers

	function kit.dress(item: any, kind: string)
		local row, buy = item.row, item.buy
		local wrapped = item.what.TextWrapped -- an event kite's two-line perk
		local x0 = ShopCard.ICON + 28 -- right of the icon
		row.Size = UDim2.new(1, 0, 0, ShopCard.HEIGHT + (if wrapped then 18 else 0))
		row:SetAttribute("ShopCard", true) -- the panel's scroll settles on cards
		row.BackgroundColor3 = hex("paper")
		row:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, tk.radius.large)
		local edge = row:FindFirstChildOfClass("UIStroke")
		edge.Color, edge.Thickness = hex("ink"), tk.stroke.regular
		make("Frame", { -- the hue spine: the card's colour code, never its only cue
			Size = UDim2.new(0, 6, 1, -24),
			Position = UDim2.fromOffset(4, 12), -- device-check: ignore (inside a Shop card)
			BackgroundColor3 = r.Color3.fromHex(item.hue),
			BorderSizePixel = 0,
		}, row)
		local icon = make("Frame", {
			Name = "Icon",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(ShopCard.ICON, ShopCard.ICON), -- device-check: ignore (fixed art, not a touch target)
			Position = UDim2.fromOffset(16, 14), -- device-check: ignore (inside a Shop card)
		}, row)
		local art = o.art.icon(kind)
		for i, role in { "kraft", art.back } do -- a kraft shadow sheet, then the disc
			local disc = make("Frame", {
				Name = if i == 1 then "Shade" else "Disc",
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromOffset(if i == 1 then 3 else 0, if i == 1 then 4 else 0), -- device-check: ignore (the shadow's offset)
				BackgroundColor3 = hex(role),
				ZIndex = i,
			}, icon)
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, disc)
			if i == 2 then
				make("UIStroke", { Color = hex("ink"), Thickness = tk.stroke.regular }, disc)
				for _, s in art.shapes do
					local piece = make("Frame", {
						AnchorPoint = r.Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(s.x, s.y), -- device-check: ignore (art inside the icon)
						Size = UDim2.fromScale(s.w, s.h),
						Rotation = s.rot or 0,
						BackgroundColor3 = hex(s.colour),
						BorderSizePixel = 0,
					}, disc)
					if s.round then
						make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, piece)
					end
					if s.edge then
						make(
							"UIStroke",
							{ Color = hex("ink"), Thickness = tk.stroke.hairline },
							piece
						)
					end
				end
			end
		end
		plain(item.name, "number")
		item.name.Position = UDim2.fromOffset(x0, 10) -- device-check: ignore (inside a Shop card)
		item.name.Size = UDim2.new(1, -x0 - 12, 0, 26)
		plain(item.what, "body")
		item.what.TextTransparency = 0.2
		item.what.Position = UDim2.fromOffset(x0, 38) -- device-check: ignore (inside a Shop card)
		item.what.Size = UDim2.new(1, -x0 - 12, 0, if wrapped then 40 else 22)

		-- The ribbon: the buy button's own face goes clear and the paper band shows through.
		local wrap = buy.Parent
		local holder = wrap.Parent
		holder.AnchorPoint = r.Vector2.new(1, 1)
		holder.Position = UDim2.new(1, -12, 1, -10) -- device-check: ignore (inside a Shop card)
		holder.Size = UDim2.new(0.45, 0, 0, 46)
		local shadow = wrap:FindFirstChildOfClass("Frame")
		if shadow and shadow ~= buy then
			shadow.Visible = false
		end
		buy.BackgroundTransparency, buy.TextScaled = 1, false
		-- No shadow to sink onto: the whole 46 px ribbon is the tap, over the 44 pt floor.
		buy.AnchorPoint, buy.Size = r.Vector2.new(0.5, 0.5), UDim2.fromScale(1, 1)
		buy.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in its ribbon)
		buy.FontFace, buy.TextSize = tk.font("label", o.Font, r.Enum), tk.size("label", o.phone)
		for _, s in buy:GetChildren() do
			local border = s:IsA("UIStroke") and s.ApplyStrokeMode == r.Enum.ApplyStrokeMode.Border
			if border or s:IsA("UIGradient") then -- the pill's face, not the label's outline
				s.Enabled = false
			end
		end
		wrap.ZIndex = 2
		local ribbon = make(
			"Frame",
			-- deep sky until a price paints it: a toggle (Auto Hatch) or a Warp never is
			{
				Name = "Ribbon",
				Size = UDim2.fromScale(1, 1),
				BorderSizePixel = 0,
				BackgroundColor3 = hex(ShopCard.RIBBON.owned),
			},
			holder
		)
		make("UIStroke", { Color = hex("ink"), Thickness = tk.stroke.hairline }, ribbon)
		local bites =
			{ -- the swallowtail cut, then the torn top edge, all in the card's face colour
				make("Frame", {
					AnchorPoint = r.Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0, 0.5), -- device-check: ignore (the ribbon's tail cut)
					Size = UDim2.fromScale(0.5, 0.5),
					SizeConstraint = r.Enum.SizeConstraint.RelativeYY,
					Rotation = 45,
					BackgroundColor3 = hex("paper"),
					BorderSizePixel = 0,
				}, ribbon),
			}
		local depths = o.tear(item.name.Text .. kind, 120)
		for i, d in depths do
			local w = 1 / #depths
			table.insert(
				bites,
				make("Frame", {
					Position = UDim2.fromScale((i - 1) * w, 0), -- device-check: ignore (a torn-edge notch)
					Size = UDim2.new(w, 1, 0, d), -- device-check: ignore (a notch a few px deep)
					BackgroundColor3 = hex("paper"),
					BorderSizePixel = 0,
				}, ribbon)
			)
		end
		for _, bite in bites do -- a clean rounded pill: no torn edge or swallowtail (Persia, 12-27)
			bite.Visible = false
		end
		make("UICorner", { CornerRadius = r.UDim.new(0, 12) }, ribbon)
		local save = make("Frame", { -- how much of a short price is saved up
			Name = "Save",
			AnchorPoint = r.Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1), -- device-check: ignore (along the ribbon's foot)
			BackgroundColor3 = hex("premium"),
			BorderSizePixel = 0,
		}, ribbon)
		motion.press(buy, ribbon) -- the ribbon squashes with the press
		o.on(buy, "Activated", function()
			if buy:GetAttribute("ShopState") == "affordable" then
				pending = { row = row, ribbon = ribbon, at = o.now() }
			end
		end)
		local last: string? = nil
		function item.card(card: any, owned: string?)
			local state = o.rules.state(card)
			buy.Text = o.rules.tag(card, o.abbreviate, owned)
			buy:SetAttribute("ShopState", state)
			ribbon.BackgroundColor3 = hex(ShopCard.RIBBON[state])
			local face = if state == "locked"
				then r.Color3.fromHex(tk.mix(tk.base.paper, tk.base.kraft, 0.35))
				else hex("paper")
			row.BackgroundColor3 = face
			for _, bite in bites do
				bite.BackgroundColor3 = face
			end
			save.Visible = state == "short"
			save.Size = UDim2.fromScale(o.rules.progress(card), 0.12)
			if last == "short" and state == "affordable" then
				motion.scale(ribbon, "pulse") -- just became affordable
			end
			last = state
			o.shop.mark(row, state)
		end
	end

	-- The server took a price (that balance just dropped): paper coins fly out of the counter
	-- into the card bought a moment ago, which pulses as they land. Gated: just the pulse.
	function kit.spent(counter: any)
		local p = pending
		pending = nil
		if p and counter and o.now() - p.at <= ShopCard.CONFIRM then
			env.fx.coins(env.fx.centre(counter), env.fx.centre(p.ribbon), {
				count = 6,
				disc = tk.base.premium,
				done = function()
					motion.scale(p.row, "pulse")
				end,
			})
		end
	end

	return kit
end

return table.freeze(ShopCard)
