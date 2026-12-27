--!strict
-- MenuIcons (#1194): every HUD menu button wears its shared/Icons medallion. On a kite diamond
-- the coin sits upright inside the sail (it's parented to the wrap, so the diamond's 45 degree
-- turn and sway leave it level); on a pill it sits in a left gutter and the label's UIPadding
-- clears it. With no wrap (a bare slot-placed button or chip) the coin goes inside the button,
-- placed in the padded space so it lands back in the gutter. A tap bumps it, so each press pops and wobbles the paper.
--
--   local icon = MenuIcons.attach(env, { wrap = wrap, button = b, kite = kite, name = "shop" })
--   MenuIcons.key(Slots, Slots.shopButton)   -- "shop": which icon a slot's button wears

local MenuIcons = {}

-- Slots.luau name -> Icons.MENU name.
MenuIcons.SLOT = table.freeze({
	shopButton = "shop",
	petsButton = "index",
	sessionButton = "session",
	perksButton = "perks",
	rebirthButton = "rebirth",
	presentButton = "quests",
	journeyButton = "journey",
	train = "train",
})
MenuIcons.SAIL = 0.62 -- the coin's side as a fraction of the diamond's, inside its inscribed circle
MenuIcons.GUTTER = 0.3 -- a pill's left share for the coin; the label centres in the rest

-- The icon a slot-placed button wears, or nil for a slot with none.
function MenuIcons.key(slots: { [string]: any }, slot: any): string?
	for name, value in slots do
		if value == slot then
			return MenuIcons.SLOT[name]
		end
	end
	return nil
end

export type Env = {
	rbx: any,
	iconArt: any, -- client/ui/IconArt
	icons: any, -- shared/Icons
	art: any, -- IconArt's env: rbx, motion, theme, tokens
}

function MenuIcons.attach(
	env: Env,
	opts: { wrap: any?, button: any, kite: any?, name: string }
): any
	local rbx, UDim2 = env.rbx, env.rbx.UDim2
	local icon = env.iconArt.new(env.art, env.icons.menu(opts.name))
	local frame = icon.frame
	frame.AnchorPoint, frame.ZIndex = rbx.Vector2.new(0.5, 0.5), opts.button.ZIndex + 1
	if opts.kite then
		local at, size = opts.kite.Position, opts.kite.Size
		frame.Position = at -- device-check: ignore (on the slot-placed diamond)
		frame.Size = UDim2.fromScale(size.X.Scale * MenuIcons.SAIL, size.Y.Scale * MenuIcons.SAIL)
	else
		local g = MenuIcons.GUTTER
		-- Inside the button its UIPadding insets the coin too: map the gutter into the rest.
		local x, w = g / 2, g * 0.9
		if not opts.wrap then
			x, w = -x / (1 - g), w / (1 - g)
		end
		frame.Position = UDim2.fromScale(x, 0.5) -- device-check: ignore (in the slot's gutter)
		frame.Size = UDim2.fromScale(w, 0.72)
		local pad = opts.button:FindFirstChildOfClass("UIPadding") or rbx.Instance.new("UIPadding")
		pad.PaddingLeft, pad.Parent = rbx.UDim.new(g, 0), opts.button
	end
	frame.Parent = opts.wrap or opts.button
	return icon
end

return table.freeze(MenuIcons)
