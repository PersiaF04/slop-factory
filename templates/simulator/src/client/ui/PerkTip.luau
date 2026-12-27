--!strict
-- PerkTip (#1179): the perk tree's tooltip, a paper strip under the tree. It shows the
-- selected perk's name, its level and what a level adds (the running total once bought),
-- and a button that reads what it will do: "Upgrade: 30 Gems" in the buy colour, or
-- "Need 12 more Gems", "Needs Tailwind" or "Maxed" on kraft. A tap on an affordable button
-- asks the server (BuyPerk), which decides; the tree repaints when the level comes back.
--
--   local tip = PerkTip.new(env)    -- env: rbx, theme, motion, phone, onTap, ask
--   tip.frame.Parent = perksList    -- a fixed-height row under the tree strip
--   tip.show(node, detail)          -- from PerkTreeView's onSelect

local PerkTip = {}

PerkTip.HEIGHT = 84 -- px

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Font/Enum
	theme: any, -- ReplicatedStorage.Simulator.Theme
	motion: any, -- env.motion: the button's press
	phone: boolean?,
	onTap: (button: any, fn: () -> ()) -> () -> (), -- Activated:Connect; returns a disconnect
	ask: (id: string) -> (), -- fires BuyPerk
}

function PerkTip.new(env: Env)
	local rbx, Theme = env.rbx, env.theme
	local UDim2, Vector2, tokens, hex = rbx.UDim2, rbx.Vector2, Theme.base, rbx.Color3.fromHex
	local function make(class: string, props: { [string]: any }, parent: any?): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local function outline(o: any)
		make("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, o)
		make("UIStroke", {
			Color = hex(tokens.ink),
			Thickness = Theme.stroke.regular,
			ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border,
		}, o)
	end
	local frame = make("Frame", {
		Name = "PerkTip",
		Size = UDim2.new(1, 0, 0, PerkTip.HEIGHT),
		BackgroundColor3 = hex(tokens.paper),
	})
	outline(frame)
	local function line(name: string, role: string, y: number): any
		return make("TextLabel", {
			Name = name,
			Size = UDim2.new(0.58, -12, 0.45, 0),
			Position = UDim2.new(0, 12, y, 4), -- device-check: ignore (inside the tooltip)
			BackgroundTransparency = 1,
			TextXAlignment = rbx.Enum.TextXAlignment.Left,
			TextWrapped = true,
			TextColor3 = hex(Theme.textOn(tokens, "paper")),
			FontFace = Theme.font(role, rbx.Font, rbx.Enum),
			TextSize = Theme.size(role, env.phone),
		}, frame)
	end
	local title, effect = line("Title", "heading", 0), line("Effect", "body", 0.45)
	local buy = make("TextButton", {
		Name = "Buy",
		Size = UDim2.new(0.42, -12, 1, -20),
		Position = UDim2.new(0.58, 0, 0, 10), -- device-check: ignore (inside the tooltip)
		AutoButtonColor = false,
		TextWrapped = true,
		FontFace = Theme.font("label", rbx.Font, rbx.Enum),
		TextSize = Theme.size("label", env.phone),
	}, frame)
	outline(buy)
	make("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, buy)

	local shown: any = nil
	local stops = {
		env.motion.press(buy),
		env.onTap(buy, function()
			if shown and shown.detail.canBuy then
				env.ask(shown.node.id)
			end
		end),
	}
	local tip = { frame = frame }
	function tip.show(node: any, detail: any)
		shown = { node = node, detail = detail }
		local surface = if detail.canBuy then "buy" else "kraft"
		title.Text, effect.Text = node.name, `{detail.level}  {detail.effect}`
		buy.Text, buy.Active = detail.button, detail.canBuy
		buy.BackgroundColor3, buy.TextColor3 =
			hex((tokens :: any)[surface]), hex(Theme.textOn(tokens, surface))
	end
	function tip.destroy()
		for _, stop in stops do
			stop()
		end
		frame:Destroy()
	end
	return tip
end

return PerkTip
