--!strict
-- TutorOverlay (#1774 U3): the generic tutorial overlay every minigame reuses — a paper
-- pill at the caller's slot reading step.text, a dot per step (lit up to index of `of`),
-- and a paper arrow with a ring aimed at step.aim: a HUD element found by name first,
-- else a world part projected each frame (part 2). A nil step hides it; arrow and ring
-- never take a tap, and the pulse respects ReducedMotion. No skip: the first run is locked.
local TutorOverlay = {}

local HALF = 14 -- px: the square a projected world point becomes

function TutorOverlay.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function round(gui: any, r: number, edge: number?): any
		new("UICorner", { CornerRadius = rbx.UDim.new(0, r) }, gui)
		return edge and new("UIStroke", { Color = hex(tokens.ink), Thickness = edge }, gui)
	end

	-- The hint pill: a kraft sheet with a paper face, the line and the step dots inside.
	local root = new(
		"Frame",
		{ Name = d.name or "TutorOverlay", BackgroundTransparency = 1, Visible = false },
		d.layer
	)
	d.Fit.apply(root, d.slot)
	-- The slot's height fits one line; the pill keeps the slot's width but takes a
	-- fixed height for two wrapped lines (a single slim line when d.slim),
	-- re-asserted on every render.
	local pill = if d.slim then 34 elseif d.phone then 62 else 72
	root.Size = UDim2.new(root.Size.X.Scale, root.Size.X.Offset, 0, pill) -- device-check: ignore (two lines of tutorial text)
	local face
	if d.slim then -- the slim variant: one dark line, no dots row (#1902 R15)
		face = new("Frame", {
			Name = "Dark",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = hex(tokens.ink),
		}, root)
		round(face, Theme.radius.small)
		new("UIStroke", { Color = hex(tokens.chalk), Thickness = Theme.stroke.hairline }, face)
	else
		for i, tone in { "kraft", "paper" } do
			face = new("Frame", {
				Name = if i == 1 then "Kraft" else "Paper",
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromOffset(0, if i == 1 then 3 else 0), -- device-check: ignore (the sheet's drop)
				BackgroundColor3 = hex(tokens[tone]),
			}, root)
			round(face, Theme.radius.small, if i == 2 then Theme.stroke.regular else nil)
		end
	end
	local line = new("TextLabel", {
		Name = "Line",
		Size = UDim2.fromScale(0.94, if d.slim then 1 else 0.74),
		Position = UDim2.fromScale(0.03, if d.slim then 0 else 0.02), -- device-check: ignore (inside the pill)
		BackgroundTransparency = 1,
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextScaled = true, -- wraps to a second line rather than truncating (slim: one line)
		TextWrapped = not d.slim,
		TextColor3 = hex(Theme.textOn(tokens, if d.slim then "ink" else "paper")),
	}, face)
	new("UITextSizeConstraint", {
		MinTextSize = 14,
		MaxTextSize = if d.slim then 14 else Theme.size("heading", d.phone),
	}, line)
	local dots = {} :: { any }
	for i = 1, 8 do -- the longest scripted run so far has four steps
		dots[i] = new("Frame", {
			Name = `Dot{i}`,
			Size = UDim2.fromOffset(6, 6), -- device-check: ignore (a dot's px size)
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = hex(tokens.chalk),
			Visible = false,
		}, face)
		round(dots[i], 3, 1) -- an ink rim, so an unlit dot still reads
	end

	-- The arrow: TourHand's one-shape pointer (a chalk triangle edged in ink, tip up;
	-- Rotation 180 points it down). The ring marks the control. Neither takes input.
	local arrow = new("Frame", {
		Name = "TutorArrow",
		BackgroundTransparency = 1,
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(56, 56), -- device-check: ignore (the pointer's own px size)
	}, d.layer)
	-- The tip rides in its own box so the idle bob never fights track()'s placement.
	local tipBox = new("Frame", {
		Name = "TipBox",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, arrow)
	for i, tone in { "ink", "chalk" } do
		local inset = if i == 1 then 0 else 0.06
		local window = new("Frame", {
			Name = `Tip{i}`,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Position = UDim2.fromScale(0.06 + inset, 0.02 + inset * 1.6), -- device-check: ignore (inside the arrow)
			Size = UDim2.fromScale(0.88 - inset * 2, 0.52 - inset), -- device-check: ignore (inside the arrow)
			ZIndex = i,
		}, tipBox)
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = 45,
			Position = UDim2.fromScale(0.5, 1), -- device-check: ignore (its centre on the base line)
			Size = UDim2.fromScale(1 / math.sqrt(2), 1 / math.sqrt(2)), -- device-check: ignore (top half shows)
			SizeConstraint = rbx.Enum.SizeConstraint.RelativeXX,
			BorderSizePixel = 0,
			BackgroundColor3 = hex(tokens[tone]),
		}, window)
	end
	if d.idle then -- the paper point bobs toward its target (gated idle motion)
		d.idle.bob(tipBox)
	end
	local ring = new("Frame", {
		Name = "TutorRing",
		BackgroundTransparency = 1,
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
	}, d.layer)
	new("UIStroke", { Color = hex(tokens.accent), Thickness = Theme.stroke.bold }, ring)
	new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, ring) -- a circle round the target

	local api = { root = root } -- root exposed so a caller can hang a chip off the pill
	local token, following = 0, nil :: any -- the live onFrame connection, if a world target
	-- Stage's UIScale scales offsets children set here; convert screen pixels into its units.
	local function layerScale(): number
		local ui = d.layer.FindFirstChild and d.layer:FindFirstChild("LayoutScale")
		local scale = ui and ui.Scale
		return if type(scale) == "number" and scale > 0 then scale else 1
	end
	local function track(rect: { x: number, y: number, w: number, h: number })
		local size, scale = d.layer.AbsoluteSize, layerScale()
		local p = d.place(rect, size.Y / scale, size.X / scale, 24) -- the arrow box is a fixed 48 px
		arrow.Rotation = if p.down then 180 else 0
		arrow.Position = UDim2.fromOffset(p.x, p.y + (if p.down then -1 else 1) * 24) -- device-check: ignore (follows its target)
		ring.Position = UDim2.fromOffset(rect.x + rect.w / 2, rect.y + rect.h / 2) -- device-check: ignore (on the target's rect)
		local m = math.max(rect.w, rect.h) + 16 -- a circle: the long side plus its margin
		ring.Size = UDim2.fromOffset(m, m) -- device-check: ignore (the target's px rect)
	end
	-- Every GuiObject up the tree must be Visible (a control in a hidden panel is no target).
	local function shown(gui: any): boolean
		local node = gui
		while node do
			if node:IsA("LayerCollector") then
				return node.Enabled
			elseif node:IsA("GuiObject") and not node.Visible then
				return false
			end
			node = node.Parent
		end
		return true -- outside the GUI tree (a spec world): treat as shown
	end
	-- What `name` aims at, as a layer-local rect: a HUD element first, then a world part
	-- whose position is projected. Returns the rect and true when it's a world target.
	local function aimRect(
		name: string
	): ({ x: number, y: number, w: number, h: number }?, boolean?)
		local lp, scale = d.layer.AbsolutePosition, layerScale()
		local gui = if d.aim then d.aim(name) else d.layer:FindFirstChild(name, true)
		if gui and gui.Visible and shown(gui) then
			local at, size = gui.AbsolutePosition - lp, gui.AbsoluteSize
			if size.X > 0 and size.Y > 0 then
				return { x = at.X / scale, y = at.Y / scale, w = size.X / scale, h = size.Y / scale }
			end
		end
		local pos = d.world and d.world(name)
		if pos and d.project then
			local x, y, on = d.project(pos)
			if on then
				return {
					x = (x - lp.X) / scale - HALF,
					y = (y - lp.Y) / scale - HALF,
					w = HALF * 2,
					h = HALF * 2,
				},
					true
			end
			return nil, true -- still a world target: the frame watch waits for it to turn visible
		end
		return nil
	end
	function api.render(step: any)
		token += 1
		if following then
			(if type(following) == "function" then following else following.Disconnect)(following)
			following = nil
		end
		root.Visible, arrow.Visible, ring.Visible = step ~= nil, false, false
		root.Size = UDim2.new(root.Size.X.Scale, root.Size.X.Offset, 0, pill) -- device-check: ignore (a relayout may re-apply the slot)
		if not step then
			return
		end
		local text = step.text
		if step.input and d.input then
			text = step.input[d.input()] or text
		end
		line.Text = text or ""
		-- The row centres on `of`, dot 1 leftmost, so progress lights left to right.
		for i, dot in dots do
			local on = not d.slim and step.of ~= nil and i <= step.of
			dot.Visible = on
			if on then
				dot.Position = UDim2.fromScale(0.5 + (i - (step.of + 1) / 2) * 0.09, 0.86) -- device-check: ignore (centred row in the pill)
				dot.BackgroundColor3 =
					hex(if i <= (step.index or 0) then tokens.accent else tokens.chalk)
			end
		end
		local rect
		if step.aim then
			rect = aimRect(step.aim)
		end
		if rect then
			arrow.Visible, ring.Visible = true, true
			track(rect)
		end
		-- Targets can appear after their step (and world targets move): re-check each frame.
		if step.aim and d.onFrame then
			local mine, aim = token, step.aim
			following = d.onFrame(function()
				if mine ~= token then
					return
				end
				local r = (aimRect(aim))
				arrow.Visible, ring.Visible = r ~= nil, r ~= nil
				if r then
					track(r)
				end
			end)
		end
		if d.motion then
			d.motion.scale(ring, "pulse")
		end
	end
	return api
end

return TutorOverlay
