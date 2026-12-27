--!strict
-- RareBanner (#1186): the server-wide rare-pull banner's paper ticket. When anyone pulls a
-- toast-worthy critter (RewardToast, sent by server/RarePulls), the ticket shows a
-- rarity-coloured stub holding the critter's own model, who pulled it, and "Legendary Gale Moth
-- x3" (shared/PullBanner's lines). The rarest tier gets a bold outline in its rarity colour.
-- Never tappable; it sends nothing back. Fixed TextSize per breakpoint, no TextScaled.
--
--   local banner = RareBanner.new(env)          -- once, on the FX layer, placed by its slot
--   remotes.RewardToast.OnClientEvent:Connect(banner.push)
--
-- new() queues pulls through shared/PullBanner so banners never overlap: the ticket slides
-- down into its slot (Motion "open"), the stub pulses (the whole card too on the loud tier),
-- holds PullBanner.hold seconds, slides back up ("close") and the next one comes. Gated
-- motion (reduced motion, Lite) shows and hides it at once, holding just as long.
--
-- Budget: about 15 instances built once and reused. Art borrows FxPool's one ViewportFrame
-- (a WorldModel and Camera per banner, cleared on release); when it is busy, a cut-paper seal.

local RareBanner = {}

RareBanner.MAX = { 600, 84 } -- px cap on the slot, so a laptop banner stays a ticket, not a bar
RareBanner.LIP = 4 -- px of kraft under the paper face: the card reads as stacked stock
RareBanner.HIDDEN = { 0, 1.2 } -- the card's AnchorPoint hung above its slot; it slides to 0, 0

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Vector3/CFrame/Color3/Font/Enum
	fx: any, -- env.fx: lease("viewport") / release
	theme: any, -- shared/Theme
	rule: any, -- shared/PullBanner
	layer: any, -- the #1133 FX ScreenGui
	place: (gui: any) -> (), -- Fit.apply with Slots.pullBanner
	rarities: { { name: string } },
	colour: (rarities: any, rarity: string) -> string, -- RewardFx.rarityColour
	models: any?, -- ReplicatedStorage.PetMeshes
	phone: boolean?,
	motion: any?, -- env.motion (new only): the slide, the pulses and the reduced-motion gate
	delay: ((number, () -> ()) -> ())?, -- task.delay (new only): the hold
}

-- The ticket, built once: `paint(banner)` dresses it for one pull, `drop()` returns its art.
function RareBanner.ticket(env: Env)
	local r, Theme, rule = env.rbx, env.theme, env.rule
	local UDim2, UDim, Enum, base = r.UDim2, r.UDim, r.Enum, env.theme.base
	local function hex(colour: string): any
		return r.Color3.fromHex(colour)
	end
	local function make(class: string, props: { [string]: any }, parent: any): any
		local inst = r.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end

	local function trim(gui: any, radius: number, thickness: number): any -- corner + ink outline
		make("UICorner", { CornerRadius = UDim.new(0, radius) }, gui)
		return make("UIStroke", { Color = hex(base.ink), Thickness = thickness }, gui)
	end
	local function list(parent: any, props: { [string]: any })
		props.SortOrder, props.VerticalAlignment =
			Enum.SortOrder.LayoutOrder, Enum.VerticalAlignment.Center
		make("UIListLayout", props, parent)
	end

	local holder = make("Frame", { Name = "RareBanner", BackgroundTransparency = 1 }, env.layer)
	env.place(holder)
	local max = r.Vector2.new(RareBanner.MAX[1], RareBanner.MAX[2])
	make("UISizeConstraint", { MaxSize = max }, holder)
	local card =
		make("Frame", { Name = "Card", Size = UDim2.fromScale(1, 1), Visible = false }, holder)
	card.AnchorPoint, card.BackgroundColor3 =
		r.Vector2.new(RareBanner.HIDDEN[1], RareBanner.HIDDEN[2]), hex(base.kraft)
	local outline = trim(card, Theme.radius.large, Theme.stroke.regular)
	-- The paper face sits a lip short of the kraft card, so the ticket reads as stacked stock.
	local face = make("Frame", { Size = UDim2.new(1, 0, 1, -RareBanner.LIP) }, card)
	face.BackgroundColor3 = hex(base.paper)
	make("UICorner", { CornerRadius = UDim.new(0, Theme.radius.large) }, face)
	local pad = UDim.new(0, 6)
	make(
		"UIPadding",
		{ PaddingTop = pad, PaddingBottom = pad, PaddingLeft = pad, PaddingRight = pad },
		face
	)
	list(face, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10) })

	-- The stub: a square of the face's height in the rarity colour, the critter on it.
	local stub =
		make("Frame", { Name = "Stub", Size = UDim2.fromScale(1, 1), LayoutOrder = 1 }, face)
	stub.SizeConstraint = Enum.SizeConstraint.RelativeYY
	trim(stub, Theme.radius.small, Theme.stroke.hairline)
	list(stub, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
	-- The seal when no model shows: a square and a diamond of paper, an eight-point cut star.
	local seal = make("Frame", { Name = "Seal", Size = UDim2.fromScale(0.6, 0.6) }, stub)
	local diamond = make("Frame", { Size = UDim2.fromScale(1, 1), Rotation = 45 }, seal)
	for _, cut in { seal, diamond } do
		cut.BackgroundColor3 = hex(base.paper)
		trim(cut, 0, Theme.stroke.hairline)
	end

	local column = make("Frame", { Size = UDim2.fromScale(0, 1), LayoutOrder = 2 }, face)
	column.BackgroundTransparency = 1
	make("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }, column)
	list(column, {})
	local function label(role: "label" | "heading", order: number): any
		return make("TextLabel", {
			LayoutOrder = order,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			FontFace = Theme.font(role, r.Font, Enum),
			TextSize = Theme.size(role, env.phone),
			TextColor3 = hex(Theme.textOn(base, "paper")),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, column)
	end
	local who, what = label("label", 1), label("heading", 2)

	local view: any = nil -- the leased ViewportFrame while a banner shows its model
	local function drawArt(id: string?)
		local source = id and env.models and env.models:FindFirstChild(id)
		local drawable = source and (source:IsA("Model") or source:IsA("BasePart"))
		view = drawable and env.fx.lease("viewport")
		seal.Visible = view == nil
		if not view then
			return
		end
		view:ClearAllChildren()
		view.Size, view.BackgroundTransparency, view.Parent = UDim2.fromScale(1, 1), 1, stub
		local model = source:Clone()
		model.Parent = make("WorldModel", {}, view)
		local pivot, size = model.CFrame, model.Size
		if model:IsA("Model") then
			pivot, size = model:GetBoundingBox()
		end
		local away = math.max(size.X, size.Y, size.Z)
		-- In front of the critter's own facing (-Z is forward), a little up and to the side.
		local at = pivot:PointToWorldSpace(r.Vector3.new(away * 0.5, away * 0.35, -away * 1.4))
		view.CurrentCamera = make("Camera", { CFrame = r.CFrame.lookAt(at, pivot.Position) }, view)
	end
	local function dropArt()
		if view then
			view:ClearAllChildren()
			env.fx.release(view)
			view = nil
		end
	end

	-- Paints `banner` (a PullBanner.take result) onto the ticket; true for the loud tier.
	local function paint(banner: any): boolean
		local tint, loud =
			env.colour(env.rarities, banner.rarity), rule.loud(env.rarities, banner.rarity)
		who.Text, what.Text = rule.lines(banner)
		stub.BackgroundColor3 = hex(tint)
		outline.Color = hex(if loud then tint else base.ink)
		outline.Thickness = if loud then Theme.stroke.bold else Theme.stroke.regular
		dropArt()
		drawArt(banner.id)
		return loud
	end

	return table.freeze({ frame = holder, card = card, stub = stub, paint = paint, drop = dropArt })
end

local function after(tween: any?, fn: () -> ())
	if tween then
		tween.Completed:Once(fn)
	else
		fn()
	end
end

-- The banner: one ticket and its queue. `push(event)` takes a RewardToast payload.
function RareBanner.new(env: Env)
	local ticket, rule, motion, delay =
		RareBanner.ticket(env), env.rule, env.motion :: any, env.delay :: any
	local card, r = ticket.card, env.rbx
	local hidden, shown =
		r.Vector2.new(RareBanner.HIDDEN[1], RareBanner.HIDDEN[2]), r.Vector2.new(0, 0)
	local queue, busy = rule.new(), false
	local function show()
		local banner = rule.take(queue)
		busy = banner ~= nil
		if not banner then
			card.Visible = false
			return
		end
		local loud = ticket.paint(banner)
		card.AnchorPoint, card.Visible = hidden, true
		after(motion.tween(card, "open", { AnchorPoint = shown }), function()
			motion.scale(ticket.stub, "pulse")
			if loud then
				motion.scale(card, "pulse")
			end
			delay(rule.hold(env.rarities, banner.rarity), function()
				after(motion.tween(card, "close", { AnchorPoint = hidden }), function()
					ticket.drop()
					show()
				end)
			end)
		end)
	end

	local api = { frame = ticket.frame }
	function api.push(event: any)
		if rule.push(queue, env.rarities, event) and not busy then
			show()
		end
	end
	return table.freeze(api)
end

return table.freeze(RareBanner)
