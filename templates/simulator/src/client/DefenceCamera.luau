--!strict
-- The Defence run camera (#1893): while MinigameSession carries "defence" the run plays on
-- a fixed high three-quarter frame over the board — the whole path (the routes' own bounds,
-- not the arena bbox with its trees) centred in the screen area the HUD leaves free: the
-- top chip strip, ~120 px of side cards each side and the bottom tray. The shot is
-- Scriptable only for the session; Custom again when it clears and on respawn (the
-- character the frame was computed against is gone).
local DefenceMaps = if game
	then require(game:GetService("ReplicatedStorage").Simulator.DefenceMaps)
	else require("../shared/DefenceMaps")

local DefenceCamera = {}

DefenceCamera.ATTR = "Minigame" -- MinigameSession.ATTR, kept a literal so specs need no game
DefenceCamera.ID = "defence"
DefenceCamera.NAME = "DefenceCamera" -- the render-step binding's name
DefenceCamera.PITCH = math.rad(60) -- steep enough that the lanes don't foreshorten
DefenceCamera.YAW = math.rad(18) -- swung off south so the Seam reads top-left
DefenceCamera.FIT = 1.08 -- margin so the board's far corners don't crop on small screens
DefenceCamera.SIDE = 120 -- px of HUD side cards kept clear, each side
DefenceCamera.TOP = 0.24 -- the chip strip's share of the viewport's height
DefenceCamera.TRAY = 0.2 -- the bottom tray's largest share

export type Deps = {
	rbx: { Enum: any, CFrame: any, Vector3: any },
	camera: () -> any?, -- workspace.CurrentCamera, read each step (it can be replaced)
	arena: () -> any?, -- the DefenceArena model: its Channel part's centre is board (0, 0)
	fov: () -> number,
	viewport: () -> (number, number), -- the camera's ViewportSize in px
	active: () -> string?, -- the session attribute now
	watch: (fn: () -> ()) -> (), -- attr changed
	respawn: (fn: () -> ()) -> (),
	bind: (name: string, fn: () -> ()) -> (), -- BindToRenderStep at Camera priority
	unbind: (name: string) -> (),
}

-- The path's board-space bounds: every route point padded by the path's half width and the
-- board's build margin (the Seam arch and Anchor face sit inside it). Returns the bounds'
-- centre (x, z) and half-extents (hx, hz).
function DefenceCamera.bounds(map: any): (number, number, number, number)
	local pad = DefenceMaps.PATH_WIDTH / 2 + DefenceMaps.MARGIN
	local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
	for _, route in map.routes do
		for _, p in route do
			x0, x1 = math.min(x0, p[1] - pad), math.max(x1, p[1] + pad)
			z0, z1 = math.min(z0, p[2] - pad), math.max(z1, p[2] + pad)
		end
	end
	return (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2
end

-- The shot for a board of half-extents `hx` by `hz` on a `vw` by `vh` px viewport with
-- vertical `fov`: how far out the camera stands so the board fits the area the HUD leaves
-- (the SIDE px card columns, the TOP and TRAY strips), and the NDC offset (nx, ny) the
-- board's centre should project at so it centres in that area.
function DefenceCamera.frame(
	hx: number,
	hz: number,
	fov: number,
	vw: number,
	vh: number
): (number, number, number)
	local usableW = math.max(vw - 2 * DefenceCamera.SIDE, vw * 0.2)
	local usableH = math.max(vh * (1 - DefenceCamera.TOP - DefenceCamera.TRAY), vh * 0.2)
	local tanV = math.tan(math.rad(fov / 2))
	local tanH = tanV * (vw / math.max(vh, 1))
	local need = math.max(
		hx / (tanH * usableW / vw),
		(hz * math.cos(DefenceCamera.PITCH)) / (tanV * usableH / vh)
	)
	local nx = ((DefenceCamera.SIDE + usableW / 2) / vw) * 2 - 1
	local ny = 1 - ((DefenceCamera.TOP * vh + usableH / 2) / vh) * 2
	return need * DefenceCamera.FIT, nx, ny
end

function DefenceCamera.new(deps: Deps)
	local held = false
	local map = DefenceMaps.MAPS[DefenceMaps.ORDER[1]]
	local cx, cz, hx, hz = DefenceCamera.bounds(map)

	local function step()
		local cam, model = deps.camera(), deps.arena()
		local channel = model and (model :: any):FindFirstChild("Channel")
		if not (cam and channel) then
			return -- the arena hasn't streamed in yet: hold the shot for next frame
		end
		local v3 = deps.rbx.Vector3
		local centre = channel.Position + v3.new(cx, 0, cz)
		local vw, vh = deps.viewport()
		local d, nx, ny = DefenceCamera.frame(hx, hz, deps.fov(), vw, vh)
		local flat = d * math.cos(DefenceCamera.PITCH)
		local eye = centre
			+ v3.new(
				flat * math.sin(DefenceCamera.YAW),
				d * math.sin(DefenceCamera.PITCH),
				flat * math.cos(DefenceCamera.YAW)
			)
		-- Aim just off the centre so it projects where the HUD-free area centres.
		local tanV = math.tan(math.rad(deps.fov() / 2))
		local tanH = tanV * (vw / math.max(vh, 1))
		local fwd = (centre - eye).Unit
		local right = fwd:Cross(v3.new(0, 1, 0)).Unit
		local up = right:Cross(fwd).Unit
		local aim = eye
			+ (fwd + right * (tanH * nx) + up * (tanV * ny)).Unit * (centre - eye).Magnitude
		local shot: any = cam
		shot.CFrame = deps.rbx.CFrame.lookAt(eye, aim)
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
		viewport = function()
			local cam = workspace.CurrentCamera
			local v = if cam then cam.ViewportSize else Vector2.new(800, 360)
			return v.X, v.Y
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
