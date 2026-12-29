--!strict
-- The Defence run camera (#1893): while MinigameSession carries "defence" the run plays on
-- a fixed high three-quarter frame over the arena — the whole path, its ledges and the
-- build pads read at a glance instead of the dark wall the follow camera faces. The shot
-- is Scriptable only for the session; Custom again when it clears and on respawn (the
-- character the frame was computed against is gone).
local DefenceCamera = {}

DefenceCamera.ATTR = "Minigame" -- MinigameSession.ATTR, kept a literal so specs need no game
DefenceCamera.ID = "defence"
DefenceCamera.NAME = "DefenceCamera" -- the render-step binding's name
DefenceCamera.PITCH = math.rad(55)
DefenceCamera.YAW = math.rad(18) -- swung off south so the Seam reads top-left
DefenceCamera.FIT = 1.08 -- margin so the board's far corners don't crop on small screens

export type Deps = {
	rbx: { Enum: any, CFrame: any, Vector3: any },
	camera: () -> any?, -- workspace.CurrentCamera, read each step (it can be replaced)
	arena: () -> any?, -- the DefenceArena model, whatever streamed in (GetBoundingBox)
	fov: () -> number,
	aspect: () -> number,
	active: () -> string?, -- the session attribute now
	watch: (fn: () -> ()) -> (), -- attr changed
	respawn: (fn: () -> ()) -> (),
	bind: (name: string, fn: () -> ()) -> (), -- BindToRenderStep at Camera priority
	unbind: (name: string) -> (),
}

-- The camera's offset (as x, y, z) from the board centre for an `x` by `z` board in `fov`
-- at `aspect`: far enough that the board fits the narrower of the two view angles, pitched
-- PITCH down and swung YAW off due south (the Anchor side, so the Seam reads top-left).
function DefenceCamera.frame(
	x: number,
	z: number,
	fov: number,
	aspect: number
): (number, number, number)
	local v = math.rad(fov / 2)
	local h = math.atan(math.tan(v) * math.max(aspect, 0.2))
	local need =
		math.max((x / 2) / math.tan(h), (z / 2 * math.cos(DefenceCamera.PITCH)) / math.tan(v))
	local d = need * DefenceCamera.FIT
	local flat = d * math.cos(DefenceCamera.PITCH)
	return flat * math.sin(DefenceCamera.YAW),
		d * math.sin(DefenceCamera.PITCH),
		flat * math.cos(DefenceCamera.YAW)
end

function DefenceCamera.new(deps: Deps)
	local held = false

	local function step()
		local cam, model = deps.camera(), deps.arena()
		if not (cam and model) then
			return -- the arena hasn't streamed in yet: hold the shot for next frame
		end
		local cf, size = (model :: any):GetBoundingBox()
		local ox, oy, oz = DefenceCamera.frame(size.X, size.Z, deps.fov(), deps.aspect())
		local at: any = cf.Position + deps.rbx.Vector3.new(ox, oy, oz)
		local shot: any = cam
		shot.CFrame = deps.rbx.CFrame.lookAt(at, cf.Position)
	end

	local function release()
		if not held then
			return
		end
		held = false
		deps.unbind(DefenceCamera.NAME)
		local cam = deps.camera()
		if cam then
			cam.CameraType = deps.rbx.Enum.CameraType.Custom
		end
	end

	local function check()
		if deps.active() == DefenceCamera.ID then
			if not held then
				held = true
				local cam = deps.camera()
				if cam then
					cam.CameraType = deps.rbx.Enum.CameraType.Scriptable
				end
				deps.bind(DefenceCamera.NAME, step)
			end
		else
			release()
		end
	end

	deps.watch(check)
	deps.respawn(release)
	check() -- a session already live when the client mounted
end

-- The live dep set, so the view mounts it in one line.
function DefenceCamera.roblox(player: Player, root: Instance): Deps
	return {
		rbx = { Enum = Enum, CFrame = CFrame, Vector3 = Vector3 },
		camera = function()
			return workspace.CurrentCamera
		end,
		arena = function()
			return root:FindFirstChild("DefenceArena", true)
		end,
		fov = function()
			local cam = workspace.CurrentCamera
			return if cam then cam.FieldOfView else 70
		end,
		aspect = function()
			local cam = workspace.CurrentCamera
			return if cam and cam.ViewportSize.Y > 0
				then cam.ViewportSize.X / cam.ViewportSize.Y
				else 1
		end,
		active = function()
			return player:GetAttribute(DefenceCamera.ATTR) :: string?
		end,
		watch = function(fn)
			player:GetAttributeChangedSignal(DefenceCamera.ATTR):Connect(fn)
		end,
		respawn = function(fn)
			player.CharacterAdded:Connect(fn)
		end,
		bind = function(name, fn)
			game:GetService("RunService")
				:BindToRenderStep(name, Enum.RenderPriority.Camera.Value, fn)
		end,
		unbind = function(name)
			game:GetService("RunService"):UnbindFromRenderStep(name)
		end,
	}
end

-- The one-line mount DefenceView calls.
function DefenceCamera.mount(player: Player, root: Instance)
	return DefenceCamera.new(DefenceCamera.roblox(player, root))
end

return DefenceCamera
