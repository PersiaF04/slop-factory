--!strict
-- Kite Locker stage (#1191): a sky card where the picked kite flies on its string in FxPool's
-- one ViewportFrame, bobbing and swaying in the wind. No viewport free (budget spent) or no
-- model: the paper kite medallion stands in. Reduced motion: the kite hangs still. The sway
-- steps on PreRender only while a kite shows; `release` gives the viewport back.
--
--   local stage = KiteStage.new(env, deps, body, 1)
--   stage.show(entry.key, build)  -- build() -> a Model in kite space, -Z facing the viewer
--   stage.release()

local KiteStage = {}

KiteStage.FOV = 36

-- Camera distance that fits a kite `span` studs across in a FOV-degree view, with a margin.
function KiteStage.distance(span: number, fov: number): number
	return math.max(0.5, span) / math.sin(math.rad(fov) / 2) * 0.62
end

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

-- env: { theme, motion, fx }; deps: { phone, iconArt, icons, art, step(fn) -> disconnect }.
function KiteStage.new(env: any, deps: any, parent: Instance, order: number)
	local T = env.theme
	local base = T.base
	local height = if deps.phone then 170 else 230
	local frame = new("Frame", { LayoutOrder = order, Size = UDim2.new(1, 0, 0, height) }, parent)
	frame.BackgroundColor3 = Color3.fromHex(base.sky)
	new("UICorner", { CornerRadius = UDim.new(0, T.radius.large) }, frame)
	new("UIStroke", { Thickness = T.stroke.bold, Color = Color3.fromHex(base.ink) }, frame)
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromHex(base.sky), Color3.fromHex(base.skyDeep)),
	}, frame)
	new("UIListLayout", { -- centres the medallion and the viewport, no hand-placed Position
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}, frame)
	local medal = deps.iconArt.new(deps.art, deps.icons.ART.journey) -- the no-viewport kite
	medal.frame.Size, medal.frame.Parent = UDim2.fromScale(1, 0.8), frame

	local view: any, stop: (() -> ())?, shown: string? = nil, nil, nil
	local stage = { frame = frame }
	function stage.release()
		if stop then
			stop()
		end
		if view then
			view:ClearAllChildren() -- the kite and camera go; the frame goes back to FxPool
			env.fx.release(view)
		end
		view, stop, shown, medal.frame.Visible = nil, nil, nil, true
	end
	function stage.show(key: string, build: () -> Model?)
		if shown == key then
			return -- already flying this one: nothing is built again
		end
		stage.release()
		shown = key
		local built = build()
		view = built and env.fx.lease("viewport")
		if not built or not view then
			if built then
				built:Destroy() -- no viewport free: the budget is spent
			end
			medal.bump() -- the medallion stays, with a little paper hop (gated)
			return
		end
		local model = built :: Model -- refined above: a model and a viewport
		medal.frame.Visible = false
		view.Size, view.BackgroundTransparency, view.Parent = UDim2.fromScale(1, 1), 1, frame
		view.Ambient, view.LightColor = Color3.fromHex(base.chalk), Color3.fromHex(base.paper)
		local world = new("WorldModel", {}, view)
		model.Parent = world
		local _, size = model:GetBoundingBox()
		local far = KiteStage.distance(math.max(size.X, size.Y, size.Z), KiteStage.FOV)
		local line = new("Part", { Anchored = true, Size = Vector3.new(0.06, far, 0.06) }, world)
		line.Color, line.CFrame = Color3.fromHex(base.chalk), CFrame.new(0, -far / 2, 0)
		local cam = new("Camera", { FieldOfView = KiteStage.FOV }, view)
		cam.CFrame = CFrame.lookAt(Vector3.new(far * 0.3, 0, -far), Vector3.zero)
		view.CurrentCamera = cam
		local rest, t = model:GetPivot(), 0
		if env.motion.enabled() then -- the kite bobs and sways in the wind
			stop = deps.step(function(dt: number)
				t += dt
				local sway = CFrame.Angles(math.sin(t * 1.1) * 0.12, 0, math.sin(t * 0.8) * 0.2)
				model:PivotTo(rest * CFrame.new(0, math.sin(t * 1.7) * size.Y * 0.05, 0) * sway)
			end)
		end
		env.motion.open(frame)
	end
	return stage
end

return KiteStage
