--!strict
-- LevelBar (#1139, part of #1131): the HUD level bar as a kite tail. A clipped fill runs along
-- the string to the next level's price, with a shine band sweeping through it. Paper bows sit
-- along the string, flutter in the wind and pop (Back.Out) as the fill reaches them, and the
-- last one is the gold goal bow. Built once: no per-frame instances, no connections of its
-- own (`step` rides the HUD's shared wind loop). Gated motion: no flutter, shine or pops; the
-- fill snaps. The server already set the level and the balance; this only shows them.
--
--   local bar = LevelBarView.new(env, { theme = Theme, rules = LevelBar, bow = PaperBow })
--   bar.root.Parent = levelCard; bar.set(0.6); bar.step(t, wind)
local LevelBarView = {}

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Font/Enum/NumberSequence(+Keypoint)
	motion: any, -- env.motion: tween, scale, scaleOf, spring, enabled
}

function LevelBarView.new(env: Env, o: { theme: any, rules: any, bow: any, tokens: any? })
	local rbx, motion, Theme, rules = env.rbx, env.motion, o.theme, o.rules
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local t = o.tokens or Theme.base
	local count = rules.BOWS
	local function new(class: string, parent: any, props: { [string]: any }): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function pill(parent: any)
		new("UICorner", parent, { CornerRadius = rbx.UDim.new(1, 0) })
	end

	local root = new("Frame", nil, { Name = "LevelBar", BackgroundTransparency = 1 })
	-- The string: an ink track, the clipped accent fill on it, and the shine inside the clip.
	local track = new("Frame", root, {
		Name = "String",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5), -- device-check: ignore (inside a slot)
		Size = UDim2.fromScale(1, 0.4),
		BackgroundColor3 = hex(t.ink),
		BackgroundTransparency = 0.35,
	})
	pill(track)
	local clip =
		new("Frame", track, { Name = "Clip", BackgroundTransparency = 1, ClipsDescendants = true })
	local fill = new("Frame", clip, { Name = "Fill", BackgroundColor3 = hex(t.accent) })
	pill(fill)
	local shine = new("Frame", clip, { Name = "Shine", BackgroundColor3 = hex(t.chalk) })
	pill(shine)
	local K = rbx.NumberSequenceKeypoint.new
	local band = new("UIGradient", shine, {
		Transparency = rbx.NumberSequence.new({
			K(0, 1),
			K(0.4, 1),
			K(0.5, 0.45),
			K(0.6, 1),
			K(1, 1),
		}),
		Offset = Vector2.new(-1, 0),
	})
	-- The bows (client/ui/PaperBow), centred on their spot along the string.
	local bows = {}
	for i = 1, count do
		local bow =
			o.bow.new(env, { theme = Theme, tokens = t, goal = i == count, name = `Bow{i}` })
		local size = if i == count then 1.6 else 1.25 -- of the tail's height: the goal bow is bigger
		bow.root.AnchorPoint, bow.root.ZIndex = Vector2.new(0.5, 0.5), 3
		bow.root.Position = UDim2.fromScale(rules.at(i, count), 0.5) -- device-check: ignore (its spot)
		bow.root.Size = UDim2.fromScale(size, size)
		bow.root.Parent = root
		bows[i] = bow
	end
	local bar = { root = root }
	local shown = 0
	local function show(p: number)
		local was = shown
		shown = math.clamp(p, 0, 1)
		clip.Size = UDim2.fromScale(shown, 1)
		local inner = UDim2.fromScale(1 / math.max(shown, 0.01), 1) -- fill and shine span the string
		fill.Size, shine.Size = inner, inner
		for i, bow in bows do -- repaint a bow only when it changes, not every spring step
			local on = rules.reached(i, count, shown)
			if bow.lit ~= on then
				bow.paint(on)
			end
		end
		for _, i in rules.crossed(was, shown, count) do
			motion.scale(bows[i].root, "pulse") -- 1.15 -> 1, Back.Out
		end
	end
	local spring = motion.spring(0, show, 1) -- critically damped: no overshoot, so no double pops
	show(0)

	-- The fill eases toward `progress` (0..1 of the next level's price).
	function bar.set(progress: number)
		spring.set(progress)
		if not motion.enabled() then -- the wind loop is stilled: settle what it left mid-swing
			bar.step(0, 0) -- no wind: bows straight; the shine waits off the bar
		end
	end

	-- Swing the bows and move the shine; the HUD's shared wind loop calls this while live.
	function bar.step(clock: number, wind: number)
		for i, bow in bows do
			bow.root.Rotation = rules.flutter(i, clock, wind)
		end
		band.Offset = Vector2.new(rules.shimmer(clock), 0)
	end

	return bar
end

return table.freeze(LevelBarView)
