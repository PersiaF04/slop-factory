--!strict
-- Shop item cards (#1176): an itemRow from init.client.luau dressed as a cut-paper card — a
-- paper face with an ink edge and a hue spine, the ShopArt icon on a disc over a kraft shadow,
-- the name and effect line in Theme type. Display only: the server decides every purchase.
--
--   local cards = ShopCard.new(env, { tokens = Tokens, art = ShopArt, Font = Font, phone = small })
--   cards.dress(item, "zone")                              -- item = itemRow's { row, name, what, buy, hue }

local ShopCard = {}

ShopCard.HEIGHT = 116 -- px: name, effect line, then the 46 px price
ShopCard.ICON = 88 -- px square of the icon disc

function ShopCard.new(env: any, o: any)
	local r, tk = env.rbx, o.tokens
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

	function kit.dress(item: any, kind: string)
		local row = item.row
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
	end

	return kit
end

return table.freeze(ShopCard)
