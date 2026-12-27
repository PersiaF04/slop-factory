--!strict
-- TextSizer (#1196): the Text size setting (100 / 125 / 150 %) on every HUD and panel label.
-- It learns a label's own size the frame after it lands on a layer (its builder is done by
-- then) and re-sizes every known label on each sync through shared/TextScale: TextSize, or a
-- TextScaled label's UITextSizeConstraint. A builder's later re-size becomes the base. Weak
-- tables, one DescendantAdded hook per layer, no per-frame work. Settings sizes itself.
--
--   env.textSizer = require(script.ui.TextSizer).mount({ roots = { hud, panels },
--   	skip = access.root, rules = Simulator.TextScale, Instance = Instance, defer = task.defer })
--   env.textSizer.apply(settings.textScale) -- on every AccessibilitySync

local TextSizer = {}

export type Options = {
	roots: { any }, -- the layers to watch (HUD and Panels)
	skip: any?, -- a subtree that sizes its own text (the Settings card)
	rules: any, -- shared/TextScale
	Instance: any,
	defer: (fn: (any) -> (), node: any) -> any, -- task.defer
}

type Base = { size: number, min: number, max: number }

local TEXT = { TextLabel = true, TextButton = true, TextBox = true }

function TextSizer.mount(o: Options)
	local rules, scale = o.rules, 1
	local base: { [any]: Base } = setmetatable({}, { __mode = "k" }) :: any
	local set: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any -- what we wrote

	local function fit(node: any)
		local b = base[node]
		if node.TextScaled then
			local c = node:FindFirstChildOfClass("UITextSizeConstraint")
			if not c and scale > 1 then
				c = o.Instance.new("UITextSizeConstraint")
				c.Parent = node
			end
			if c then
				c.MinTextSize, c.MaxTextSize = rules.bounds(b.min, b.max, scale)
			end
			return
		end
		if set[node] and node.TextSize ~= set[node] then
			b.size = node.TextSize -- its builder re-sized it
		end
		node.TextSize = rules.size(b.size, scale)
		set[node] = node.TextSize
	end

	local function track(node: any)
		if not TEXT[node.ClassName] or base[node] or node.Parent == nil then
			return
		end
		if o.skip and (node == o.skip or node:IsDescendantOf(o.skip)) then
			return
		end
		local c = node:FindFirstChildOfClass("UITextSizeConstraint")
		base[node] = {
			size = node.TextSize,
			min = if c then c.MinTextSize else 1,
			max = if c then c.MaxTextSize else 100,
		}
		if scale > 1 then
			fit(node)
		end
	end

	local hooks = {}
	for _, root in o.roots do
		for _, node in root:GetDescendants() do
			track(node)
		end
		table.insert(
			hooks,
			root.DescendantAdded:Connect(function(node)
				if TEXT[node.ClassName] then
					o.defer(track, node)
				end
			end)
		)
	end

	return {
		-- The synced textScale (1, 1.25 or 1.5): re-sizes every known label once.
		apply = function(next: number)
			if next == scale then
				return
			end
			scale = next
			for node in base do
				if node.Parent ~= nil then
					fit(node)
				end
			end
		end,
		stop = function()
			for _, hook in hooks do
				hook:Disconnect()
			end
		end,
	}
end

return table.freeze(TextSizer)
