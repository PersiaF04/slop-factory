--!strict
-- Kite Dive's flight on the client (#1167): steers the character the server dropped and has
-- DiveRings draw the trail where the server judges it (Skydive.path, same seed). The steering is
-- the camera's tilt (look down to tuck, look out to carve), or the move stick when it is held,
-- and the open kite glides. It is all feel: the server samples the character and pays, and
-- nothing here claims a ring or a reward. DiveFeel dresses the fall. Deps are injected so
-- specs run it under Lune.
local DiveFlight = {}

export type Deps = {
	spec: any,
	Skydive: any,
	rbx: any, -- Vector3, Enum
	feel: any, -- DiveFeel
	rings: any, -- DiveRings
	world: any, -- workspace (Gravity)
	character: () -> any?,
	camera: () -> any,
	onStep: (fn: (dt: number) -> ()) -> () -> (), -- PreSimulation; returns a disconnect
}

DiveFlight.EASE = 3 -- per second: how fast the velocity eases toward the steered one

function DiveFlight.new(deps: Deps)
	local rbx, spec, Skydive = deps.rbx, deps.spec, deps.Skydive
	local Vector3 = rbx.Vector3
	local self, run: any = {}, nil

	local function step(dt: number)
		run.t += dt
		local character = deps.character()
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (root and humanoid) or run.t < Skydive.GRACE then
			return -- the server's move to the drop is still replicating
		end
		if not run.dressed then
			run.dressed = true
			deps.feel.start(root)
		end
		local v, cam = root.AssemblyLinearVelocity, deps.camera()
		run.speed = v.Magnitude
		local down = humanoid.FloorMaterial ~= rbx.Enum.Material.Air and run.t > 1
		if not down then -- steer: the camera's tilt, or the move stick when it is held
			local look, move = cam.CFrame.LookVector, humanoid.MoveDirection
			if move.Magnitude > 0.1 then
				look = Vector3.new(move.X, look.Y, move.Z).Unit
			end
			local want = Skydive.velocity(spec, run.open, { x = look.X, y = look.Y, z = look.Z })
			if run.slow and not run.open then -- the guided first drop falls at half speed
				want.y *= 0.5
			end
			local eased =
				v:Lerp(Vector3.new(want.x, want.y, want.z), math.min(1, dt * DiveFlight.EASE))
			-- plus this frame's gravity, which physics takes back: steady flight is at `want`
			root.AssemblyLinearVelocity = eased + Vector3.new(0, deps.world.Gravity * dt, 0)
		end
		deps.feel.update(dt, math.clamp(run.speed / Skydive.top(spec), 0, 1), down)
	end

	-- DiveSync "start": the server has dropped the character at `drop`.
	function self.start(at: any)
		self.stop()
		run = { land = at.land, open = false, t = 0, speed = 0, slow = at.tutorial == true }
		deps.rings.show(Skydive.path(spec, at.drop, at.land, at.seed))
		run.stop = deps.onStep(step)
	end

	function self.ring(i: number)
		deps.rings.pass(i)
	end

	function self.flare()
		if run then
			run.open = true
		end
	end

	-- What the HUD shows: studs/s, and the height over the target pad (nil between dives).
	function self.reading(): (number, number?)
		local character = run and deps.character()
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return if run then run.speed else 0, if root then root.Position.Y - run.land.y else nil
	end

	function self.stop()
		if run then
			run.stop()
			deps.feel.stop()
		end
		deps.rings.clear()
		run = nil
	end
	return self
end

return DiveFlight
