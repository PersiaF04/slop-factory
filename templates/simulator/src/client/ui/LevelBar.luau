--!strict
-- LevelBar (#1139, part of #1131): the HUD level bar as a kite tail. A clipped fill runs along
-- the string to the next level's price, with a shine band sweeping through it. Paper bows sit
-- along the string, flutter in the wind and pop (Back.Out) as the fill reaches them, and the
-- last one is the gold goal bow. A level-up flashes the bar, slams a "LEVEL 12!" stamp over it
-- and throws a few pooled flecks, and the bows refill from empty. Built once: no per-frame instances, no connections of its
-- own (`step` rides the HUD's shared wind loop). Gated motion: no flutter, shine, pops, flash or
-- flecks; the fill snaps and the stamp shows still. The server already set the level and the balance; this only shows them.
--
--   local bar = LevelBarView.new(env, { theme = Theme, rules = LevelBar, bow = PaperBow })
--   bar.root.Parent = levelCard; bar.set(0.6); bar.step(t, wind); bar.levelled(12)
--   bar.stamp.Parent = levelCard -- Sibling ZIndex: lift the stamp over the card's text and disc
local LevelBarView = {}

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Font/Enum/NumberSequence(+Keypoint)
	motion: any, -- env.motion: tween, scale, scaleOf, spring, enabled
	fx: any, -- env.fx: the flecks are its pooled images
	delay: (number, () -> ()) -> (), -- task.delay
}

function LevelBarView.new(
	env: Env,
	o: { theme: any, rules: any, bow: any, tokens: any?, phone: boolean? }
)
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
	local flash = new("Frame", track, {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = hex(t.chalk),
		BackgroundTransparency = 1,
		ZIndex = 2,
	})
	pill(flash)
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
	-- The stamp over the bar's text line, and its flecks.
	local stamp = new("TextLabel", root, {
		Name = "Stamp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, -0.3), -- device-check: ignore (centred on the card the tail hangs in)
		Size = UDim2.new(),
		AutomaticSize = rbx.Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size("heading", o.phone),
		TextColor3 = hex(t.premium),
		Rotation = rules.STAMP_TILT,
		Visible = false,
		ZIndex = 6,
	})
	local ink = new("UIStroke", stamp, { Color = hex(t.ink), Thickness = Theme.stroke.bold })

	local bar = { root = root, stamp = stamp }
	local shown, goalP, gen, flecks = 0, 0, 0, {} :: { any }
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
		goalP = progress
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

	local function clearFlecks()
		for _, piece in flecks do
			piece.Rotation = 0 -- the image pool also serves coins, which never set it
			env.fx.release(piece)
		end
		table.clear(flecks)
	end

	-- The player reached HUD level `level`: flash, stamp, flecks, and the bows refill from empty.
	function bar.levelled(level: number)
		gen += 1
		local mine, live = gen, motion.enabled()
		clearFlecks()
		spring.snap(0)
		-- Refill a beat later, after the same frame's balance change, so it fills to the new price.
		env.delay(0, function()
			if gen == mine then
				spring.set(goalP)
			end
		end)
		if live then
			flash.BackgroundTransparency = 0.15
			motion.tween(flash, "fade", { BackgroundTransparency = 1 })
		end
		stamp.Text, stamp.Visible, stamp.TextTransparency, ink.Transparency =
			rules.stamp(level), true, 0, 0
		motion.scaleOf(stamp).Scale = if live then rules.STAMP_FROM else 1
		motion.tween(motion.scaleOf(stamp), "open", { Scale = 1 })
		for i = 1, if live then rules.CONFETTI else 0 do
			local piece = env.fx.lease("image")
			if not piece then
				break
			end
			table.insert(flecks, piece)
			piece.Image, piece.ImageTransparency, piece.BackgroundTransparency = "", 1, 0
			piece.BackgroundColor3 = hex(if i % 2 == 0 then t.premium else t.accent)
			piece.AnchorPoint, piece.Rotation = Vector2.new(0.5, 0.5), i * 70
			piece.Size = UDim2.fromScale(0.08, 0.2) -- a fleck, sized to the stamp
			piece.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (the stamp centre)
			piece.ZIndex, piece.Parent = 5, stamp
			local a = 2 * math.pi * (i - 0.5) / rules.CONFETTI
			motion.tween(piece, "scatter", {
				Position = UDim2.fromScale(0.5 + math.cos(a) * 0.7, 0.5 + math.sin(a) * 1.4), -- device-check: ignore (a fleck's flight)
				Rotation = piece.Rotation + 180,
			})
		end
		env.delay(rules.STAMP_HOLD, function()
			if gen ~= mine then
				return
			end
			motion.tween(stamp, "fade", { TextTransparency = 1 })
			motion.tween(ink, "fade", { Transparency = 1 })
			for _, piece in flecks do
				motion.tween(piece, "fade", { BackgroundTransparency = 1 })
			end
			env.delay(rules.STAMP_HOLD, function()
				if gen == mine then
					stamp.Visible = false
					clearFlecks()
				end
			end)
		end)
	end

	return bar
end

return table.freeze(LevelBarView)
