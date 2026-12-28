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
	local face
	for i, tone in { "kraft", "paper" } do
		face = new("Frame", {
			Name = if i == 1 then "Kraft" else "Paper",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, if i == 1 then 3 else 0), -- device-check: ignore (the sheet's drop)
			BackgroundColor3 = hex(tokens[tone]),
		}, root)
		round(face, Theme.radius.small, if i == 2 then Theme.stroke.regular else nil)
	end
	local line = new("TextLabel", {
		Name = "Line",
		Size = UDim2.fromScale(0.94, 0.62),
		Position = UDim2.fromScale(0.03, 0.03), -- device-check: ignore (inside the pill)
		BackgroundTransparency = 1,
		FontFace = Theme.font("body", rbx.Font, rbx.Enum),
		TextSize = Theme.size("body", d.phone),
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
		TextTruncate = rbx.Enum.TextTruncate.AtEnd,
	}, face)
	local dots = {} :: { any }
	for i = 1, 8 do -- the longest scripted run so far has four steps
		dots[i] = new("Frame", {
			Name = `Dot{i}`,
			Position = UDim2.fromScale(0.5 - (i - 0.5) * 0.07, 0.78), -- device-check: ignore (centred row in the pill)
			Size = UDim2.fromOffset(6, 6), -- device-check: ignore (a dot's px size)
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = hex(tokens.chalk),
			Visible = false,
		}, face)
		round(dots[i], 3)
	end

	-- The arrow: TourHand's one-shape pointer (a chalk triangle edged in ink, tip up;
	-- Rotation 180 points it down). The ring marks the control. Neither takes input.
	local arrow = new("Frame", {
		Name = "TutorArrow",
		BackgroundTransparency = 1,
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(48, 48), -- device-check: ignore (the pointer's own px size)
	}, d.layer)
	for i, tone in { "ink", "chalk" } do
		local inset = if i == 1 then 0 else 0.06
		local window = new("Frame", {
			Name = `Tip{i}`,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Position = UDim2.fromScale(0.1 + inset, 0.05 + inset * 1.6), -- device-check: ignore (inside the arrow)
			Size = UDim2.fromScale(0.8 - inset * 2, 0.4 - inset), -- device-check: ignore (inside the arrow)
			ZIndex = i,
		}, arrow)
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
	local ring = new("Frame", {
		Name = "TutorRing",
		BackgroundTransparency = 1,
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
	}, d.layer)
	new("UIStroke", { Color = hex(tokens.accent), Thickness = Theme.stroke.bold }, ring)
	round(ring, Theme.radius.small)

	local api = {}
	local token, following = 0, nil :: any -- the live onFrame connection, if a world target
	local function track(rect: { x: number, y: number, w: number, h: number })
		local size = d.layer.AbsoluteSize
		local p = d.place(rect, size.Y, size.X, 24) -- the arrow box is a fixed 48 px
		arrow.Rotation = if p.down then 180 else 0
		arrow.Position = UDim2.fromOffset(p.x, p.y + (if p.down then -1 else 1) * 24) -- device-check: ignore (follows its target)
		ring.Position = UDim2.fromOffset(rect.x + rect.w / 2, rect.y + rect.h / 2) -- device-check: ignore (on the target's rect)
		ring.Size = UDim2.fromOffset(rect.w + 12, rect.h + 12) -- device-check: ignore (the target's px rect)
	end
	-- What `name` aims at, as a layer-local rect: a HUD element first, then a world part
	-- whose position is projected. Returns the rect and true when it's a world target.
	local function aimRect(
		name: string
	): ({ x: number, y: number, w: number, h: number }?, boolean?)
		local lp = d.layer.AbsolutePosition
		local gui = d.aim and d.aim(name)
		if gui and gui.Visible then
			local at, size = gui.AbsolutePosition - lp, gui.AbsoluteSize
			if size.X > 0 and size.Y > 0 then
				return { x = at.X, y = at.Y, w = size.X, h = size.Y }
			end
		end
		local pos = d.world and d.world(name)
		if pos and d.project then
			local x, y, on = d.project(pos)
			if on then
				return { x = x - lp.X - HALF, y = y - lp.Y - HALF, w = HALF * 2, h = HALF * 2 },
					true
			end
		end
		return nil
	end
	function api.render(step: any)
		token += 1
		if following then
			following:Disconnect()
			following = nil
		end
		root.Visible, arrow.Visible, ring.Visible = step ~= nil, false, false
		if not step then
			return
		end
		line.Text = step.text or ""
		for i, dot in dots do
			dot.Visible = step.of ~= nil and i <= step.of
			dot.BackgroundColor3 =
				hex(if i <= (step.index or 0) then tokens.accent else tokens.chalk)
		end
		local rect, world
		if step.aim then
			rect, world = aimRect(step.aim)
		end
		if rect then
			arrow.Visible, ring.Visible = true, true
			track(rect)
		end
		-- A world target moves with the camera: re-project each frame this step shows.
		if world and d.onFrame then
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
