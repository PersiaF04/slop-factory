--!strict
-- CritterView (#1140): a critter's own PetMeshes model in FxPool's one pooled ViewportFrame,
-- shared by the rare-pull banner (#1186) and the hatch reveal. `show` leases the viewport,
-- clones the model into a WorldModel and aims a camera at its front; `turn` orbits the camera
-- (the reveal's live spin); `drop` clears the clone and gives the viewport back. When the pool
-- is busy or the critter has no model, `show` returns false and the caller draws its fallback.
--
--   local view = CritterView.new({ rbx = rbx, fx = env.fx, models = PetMeshes })
--   if not view.show(stub, "gale_moth", 0.34) then seal.Visible = true end
--   view.turn(angle); view.drop()
local CritterView = {}

CritterView.AWAY = 1.5 -- camera distance in model sizes
CritterView.RISE = 0.35 -- camera height in model sizes, looking a little down on the critter

export type Env = {
	rbx: any, -- Instance/UDim2/Vector3/CFrame
	fx: any, -- env.fx: lease("viewport") / release
	models: any?, -- ReplicatedStorage.PetMeshes
}

function CritterView.new(env: Env)
	local r = env.rbx
	local view: any, orbit: any = nil, nil -- the leased ViewportFrame and the model's frame
	local v = {}

	function v.drop()
		if view then
			view:ClearAllChildren()
			env.fx.release(view)
			view, orbit = nil, nil
		end
	end

	-- Orbits the camera `angle` radians round the critter; 0 is straight in front of it (-Z).
	function v.turn(angle: number)
		if orbit then
			local d = orbit.away * CritterView.AWAY
			local eye = r.Vector3.new(
				math.sin(angle) * d,
				orbit.away * CritterView.RISE,
				-math.cos(angle) * d
			)
			orbit.camera.CFrame =
				r.CFrame.lookAt(orbit.pivot:PointToWorldSpace(eye), orbit.pivot.Position)
		end
	end

	-- The model of critter `id` filling `parent`, seen from `angle`; false when none shows.
	function v.show(parent: any, id: string?, angle: number?): boolean
		v.drop()
		local source = id and env.models and env.models:FindFirstChild(id)
		if not (source and (source:IsA("Model") or source:IsA("BasePart"))) then
			return false
		end
		view = env.fx.lease("viewport")
		if not view then
			return false
		end
		view:ClearAllChildren()
		view.Size, view.BackgroundTransparency = r.UDim2.fromScale(1, 1), 1 -- device-check: ignore (fills its slot-placed parent)
		view.Parent = parent
		local world = r.Instance.new("WorldModel")
		world.Parent = view
		local model = source:Clone()
		model.Parent = world
		local pivot, size -- a Model has no CFrame or Size of its own: index them only on a part
		if model:IsA("Model") then
			pivot, size = model:GetBoundingBox()
		else
			pivot, size = model.CFrame, model.Size
		end
		local camera = r.Instance.new("Camera")
		camera.Parent = view
		view.CurrentCamera = camera
		orbit = { pivot = pivot, away = math.max(size.X, size.Y, size.Z), camera = camera }
		v.turn(angle or 0)
		return true
	end

	return table.freeze(v)
end

return table.freeze(CritterView)
