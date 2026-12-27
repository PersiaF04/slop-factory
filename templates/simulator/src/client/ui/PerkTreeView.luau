--!strict
-- PerkTreeView (#1179): the Perks card's upgrade tree. PerkKite kites hang on PerkStrings kite
-- strings in a sky strip that pans sideways: touch drag, the wheel, or a pad's selection
-- scrolling the selected kite into view. Tapping a kite selects it, and onSelect hands its
-- PerkTree.detail to the tooltip. refresh() re-reads every level and the balance; a level
-- that rose since the last refresh is a grant from the server, so that kite bursts.
--
--   local view = PerkTreeView.new(env, Config)   -- env: see Env
--   view.frame.Parent = perksList                -- a fixed-height strip at the top of the card
--   view.refresh()                               -- after a Perk_<id> attribute or a balance moves

local PerkTreeView = {}

PerkTreeView.GAP = { x = 120, y = 96 } -- px between columns and rows
PerkTreeView.PAD = 12 -- px under the last row

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Font/Enum
	theme: any, -- ReplicatedStorage.Simulator.Theme
	tree: any, -- ReplicatedStorage.Simulator.PerkTree
	kite: any, -- client/ui/PerkKite
	strings: any, -- client/ui/PerkStrings
	motion: any, -- env.motion
	fx: any, -- env.fx
	phone: boolean?,
	onSelect: (node: any, detail: any) -> (), -- the tooltip shows the selected kite's detail
	onTap: (button: any, fn: () -> ()) -> () -> (), -- Activated:Connect; returns a disconnect
	balance: () -> number, -- the tree currency's balance
	level: (id: string) -> number, -- the Perk_<id> attribute
	abbreviate: (number) -> string,
}

function PerkTreeView.new(env: Env, config: any)
	local rbx, Theme, PerkTree, tokens = env.rbx, env.theme, env.tree, env.theme.base
	local G, nodes, UDim2 = PerkTreeView.GAP, PerkTree.nodes(config), rbx.UDim2
	local spots, cols, rows = PerkTree.layout(config)
	local strip = rbx.Instance.new("ScrollingFrame")
	strip.Name = "PerkTree"
	strip.Size = UDim2.new(1, 0, 0, rows * G.y + PerkTreeView.PAD)
	strip.CanvasSize = UDim2.new(0, cols * G.x, 1, 0) -- device-check: ignore (the tree's width)
	strip.ScrollingDirection = rbx.Enum.ScrollingDirection.X
	strip.ScrollBarThickness, strip.ScrollBarImageColor3 = 6, rbx.Color3.fromHex(tokens.ink)
	strip.BackgroundColor3, strip.BackgroundTransparency = rbx.Color3.fromHex(tokens.sky), 0.35
	strip.BorderSizePixel, strip.SelectionGroup = 0, true
	local corner = rbx.Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = rbx.UDim.new(0, Theme.radius.large), strip
	-- A kite's diamond centre: the middle of its grid cell, lifted by half its name's height.
	local function centre(id: string): any
		local s, lift = spots[id], env.kite.NAME / 2
		return { x = (s.col - 0.5) * G.x, y = (s.row - 0.5) * G.y + PerkTreeView.PAD / 2 - lift }
	end
	local strings = env.strings.new(env, config, strip, centre) -- first, so kites draw over

	local kites, stops, shown, selected = {}, {}, {}, nodes[1]
	local view = { frame = strip }
	function view.refresh()
		local balance, data = env.balance(), { perkTree = {} }
		for _, node in nodes do
			data.perkTree[node.id] = env.level(node.id)
		end
		strings.hang(data)
		for _, node in nodes do
			local detail = PerkTree.detail(config, data, node, balance, env.abbreviate)
			kites[node.id].paint(detail, node == selected)
			local level = data.perkTree[node.id]
			if shown[node.id] and level > shown[node.id] then
				kites[node.id].burst()
			end
			shown[node.id] = level
			if node == selected then
				env.onSelect(node, detail)
			end
		end
	end
	for _, node in nodes do
		local kite, c = env.kite.new(env, node, G.x), centre(node.id)
		kite.hit.Position = UDim2.fromOffset(c.x, c.y + env.kite.NAME / 2) -- device-check: ignore (in the tree canvas)
		kite.hit.Name, kite.hit.Parent = node.id, strip
		kites[node.id] = kite
		table.insert(stops, env.motion.press(kite.hit, kite.visual))
		table.insert(
			stops,
			env.onTap(kite.hit, function()
				selected = node
				view.refresh()
			end)
		)
	end
	function view.selected(): any
		return selected
	end
	function view.destroy()
		for _, stop in stops do
			stop()
		end
		strip:Destroy()
	end
	view.refresh()
	return view
end

return PerkTreeView
