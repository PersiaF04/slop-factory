--!strict
-- Critter Index detail page (#1177): tapping a slot opens the critter on a paper stage inside
-- the book card. Its model turns in FxPool's one ViewportFrame; an undiscovered one turns as an
-- ink silhouette, with a hint at the egg that hatches it. No viewport free (budget spent), no
-- model, or reduced motion: the stage stays still or shows the slot's portrait card instead.
-- The turn steps on PreRender only while the page is open; closing it releases everything.

local CritterDetail = {}

CritterDetail.TURN = 0.6 -- radians a second: a slow showroom turn
CritterDetail.FOV = 40

-- The hint line under the name: owned count, the egg to hatch it from, or where gifts come from.
function CritterDetail.line(text: any, entry: any, page: any): string
	if entry.found then
		return string.format(text.owned, entry.count)
	elseif page.gift then
		return text.gift
	end
	return string.format(text.hatchFrom, page.egg or page.name)
end

-- Camera distance that fits a model of extents (x, y, z) in a FOV-degree view, with a margin.
function CritterDetail.distance(x: number, y: number, z: number, fov: number): number
	local radius = math.max(0.5, math.sqrt(x * x + y * y + z * z) / 2)
	return radius / math.sin(math.rad(fov) / 2) * 1.08
end

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

-- env: { motion, fx, theme (the Theme module), models (PetMeshes folder or nil), step (PreRender
-- hook returning a disconnect), text (CritterIndex.TEXT), phone }. The stage fills `host`, the
-- card's body, so the card's own close button stays on top.
function CritterDetail.mount(env: any, card: GuiObject, host: Instance)
	local T, base = env.theme, env.theme.base
	local stage = new("Frame", {
		Name = "CritterDetail",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex(base.paper),
		Visible = false,
		ZIndex = 20, -- over the book's page
	}, host)
	new("UICorner", { CornerRadius = UDim.new(0, T.radius.large) }, stage)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}, stage)
	new("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 6),
	}, stage)
	local back = new("TextButton", {
		LayoutOrder = 1,
		Size = UDim2.new(0.4, 0, 0, 44),
		BackgroundColor3 = Color3.fromHex(base.close),
		TextColor3 = Color3.fromHex(T.textOn(base, "close")),
		FontFace = T.font("label", Font, Enum),
		TextSize = T.size("label", env.phone),
		Text = env.text.back,
	}, stage)
	new("UICorner", { CornerRadius = UDim.new(0, T.radius.small) }, back)
	new(
		"UIStroke",
		{ Color = Color3.fromHex(base.ink), ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
		back
	)
	local hold = new("Frame", {
		LayoutOrder = 2,
		Size = UDim2.fromScale(0.62, 0.5),
		BackgroundColor3 = Color3.fromHex(base.sky),
	}, stage)
	new("UIAspectRatioConstraint", {}, hold)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, hold)
	local ring = new(
		"UIStroke",
		{ Thickness = T.stroke.bold, ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
		hold
	)
	local function words(role: string, order: number): any
		return new("TextLabel", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, T.size(role, env.phone) + 8),
			BackgroundTransparency = 1,
			FontFace = T.font(role, Font, Enum),
			TextSize = T.size(role, env.phone),
			TextColor3 = Color3.fromHex(base.ink),
			TextWrapped = true,
		}, stage)
	end
	local name, rarity, hint = words("heading", 3), words("label", 4), words("body", 5)

	local view: any, stop: (() -> ())?, angle = nil, nil, 0
	local detail = {}
	function detail.close()
		if stop then
			stop()
		end
		if view then
			view:ClearAllChildren() -- the cloned model and camera go; the frame goes back
			env.fx.release(view)
		end
		view, stop, stage.Visible = nil, nil, false
	end
	function detail.open(entry: any, page: any, colour: string)
		detail.close()
		name.Text = if entry.found then entry.name else env.text.unknown
		rarity.Text = entry.rarity -- in ink: its colour is on the ring, the word must read
		hint.Text = CritterDetail.line(env.text, entry, page)
		ring.Color, hold.BackgroundColor3 =
			Color3.fromHex(colour),
			Color3.fromHex(if entry.found then T.mix(colour, base.paper, 0.6) else base.kraft)
		local source = env.models and env.models:FindFirstChild(entry.id)
		view = source and env.fx.lease("viewport")
		if view then
			view.Size, view.BackgroundTransparency, view.Parent = UDim2.fromScale(1, 1), 1, hold
			-- Unfound: no light and an ink tint, so it turns as a flat ink silhouette.
			local light = Color3.fromHex(if entry.found then base.chalk else base.ink)
			view.ImageColor3, view.Ambient, view.LightColor = light, light, light
			local world = new("WorldModel", {}, view)
			local model = source:Clone()
			model.Parent = world
			local pivot, size = model:GetBoundingBox()
			local far = CritterDetail.distance(size.X, size.Y, size.Z, CritterDetail.FOV)
			local cam = new("Camera", { FieldOfView = CritterDetail.FOV }, view)
			view.CurrentCamera = cam
			local function aim()
				local eye = Vector3.new(math.sin(angle) * far, far * 0.25, math.cos(angle) * far)
				cam.CFrame = CFrame.lookAt(pivot.Position + eye, pivot.Position)
			end
			aim()
			if env.motion.enabled() then
				stop = env.step(function(dt: number)
					angle = (angle + dt * CritterDetail.TURN) % (2 * math.pi)
					aim()
				end)
			end
		end
		stage.Visible = true
		env.motion.open(hold)
		local guiService = game:GetService("GuiService")
		if guiService.SelectedObject then -- a gamepad lands on Back, not a slot under the stage
			guiService.SelectedObject = back
		end
	end
	back.Activated:Connect(detail.close)
	env.motion.press(back)
	card:GetPropertyChangedSignal("Visible"):Connect(function()
		if not card.Visible then
			detail.close() -- a shut card never keeps a turning critter
		end
	end)
	return detail
end

return CritterDetail
