--!strict
-- The Critter Defence tutorial overlay (#1611): while DefenceSync walks a new defender
-- through step = place|watch|buy|go|done, a slim paper pill in the lower middle reads one
-- short line (Defence.TEXT.tutorial, eight words or fewer) and a paper arrow with a ring
-- marks the control it names — a build pad (world, projected each frame it shows), the
-- GO chip, the wave card or the tower tray. Arrow and ring are plain Frames: they never
-- take a tap. `done` shows its line alone; anything unknown hides the overlay.
local DefenceTutor = {}

-- Step -> the control the arrow names: a GuiObject in `aim`, or "pad" for the world pad
-- `aim.pad()` projects through `d.project`. No target found: the line still shows.
local AIM = { place = "pad", watch = "wave", buy = "tray", go = "go" }
local HALF = 14 -- px: the square a projected pad becomes

function DefenceTutor.mount(d: any)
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

	-- The hint line: a paper pill on a kraft sheet, between the menu rail and the jump
	-- button — the afk banner's slot shape, so the middle stays the character's.
	local root = new(
		"Frame",
		{ Name = "DefenceTutor", BackgroundTransparency = 1, Visible = false },
		d.layer
	)
	d.Fit.apply(root, d.slot)
	local face
	for i, tone in { "kraft", "paper" } do
		face = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, if i == 1 then 3 else 0), -- device-check: ignore (the sheet's drop)
			BackgroundColor3 = hex(tokens[tone]),
		}, root)
		round(face, Theme.radius.small, if i == 2 then Theme.stroke.regular else nil)
	end
	local line = new("TextLabel", {
		Name = "Line",
		Size = UDim2.fromScale(0.94, 0.9),
		Position = UDim2.fromScale(0.03, 0.05), -- device-check: ignore (inside the pill)
		BackgroundTransparency = 1,
		FontFace = Theme.font("body", rbx.Font, rbx.Enum),
		TextSize = Theme.size("body", d.phone),
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
		TextTruncate = rbx.Enum.TextTruncate.AtEnd,
	}, face)

	-- The arrow: TourHand's one-shape pointer (a white triangle edged in ink, tip up;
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
	-- The control a step names, as a layer-local rect; nil when it isn't drawn.
	local function aimRect(key: string): { x: number, y: number, w: number, h: number }?
		local lp = d.layer.AbsolutePosition
		if key == "pad" then
			local pos = d.aim.pad and d.aim.pad()
			if not pos or not d.project then
				return nil
			end
			local x, y, on = d.project(pos)
			if not on then
				return nil
			end
			return { x = x - lp.X - HALF, y = y - lp.Y - HALF, w = HALF * 2, h = HALF * 2 }
		end
		local aim = d.aim[key] -- a GuiObject, or a resolver for one (the tray streams in)
		local target = if type(aim) == "function" then aim() else aim
		if not target or not target.Visible then
			return nil
		end
		local at, size = target.AbsolutePosition - lp, target.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return nil
		end
		return { x = at.X, y = at.Y, w = size.X, h = size.Y }
	end
	function api.render(step: any)
		token += 1
		if following then
			following:Disconnect()
			following = nil
		end
		local text = d.text[step]
		root.Visible, arrow.Visible, ring.Visible = text ~= nil, false, false
		if not text then
			return
		end
		line.Text = text
		local key = AIM[step]
		local rect = key and aimRect(key)
		if rect then
			arrow.Visible, ring.Visible = true, true
			track(rect)
		end
		-- A world pad moves with the camera: re-project each frame this step shows.
		if key == "pad" and d.onFrame then
			local mine = token
			following = d.onFrame(function()
				if mine ~= token then
					return
				end
				local r = aimRect("pad")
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

return DefenceTutor
