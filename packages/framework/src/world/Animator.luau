--!strict
-- Client ambience animator (#777): each frame `tick` applies the Ambience maths to the
-- tagged dressing — DriftCloud parts drift on the wind inside `bounds`, Sway/Spin/Bob
-- offset their rest CFrame, Pulse oscillates Transparency. `mount` wires the tag
-- signals so parts are caught as they stream in and dropped as they stream out. A part
-- moved by anything else (the server) takes that pose as its new rest (#1168).
local Ambience = require("./Ambience")
local Cleanup = require("../Cleanup")

local Animator = {}

Animator.TAGS = { "DriftCloud", "Sway", "Spin", "Bob", "Pulse" }
Animator.DEFAULT_BOUNDS =
	{ min = { X = -512, Y = -256, Z = -512 }, max = { X = 512, Y = 512, Z = 512 } }

-- Optional per-part attributes override the defaults: `amplitude` (degrees or studs),
-- `speed`, `phase` (a fixed seed, Spin in degrees: parts sharing one turn in step), and
-- for Pulse `low`/`high` transparency bounds.
local DEFAULTS = {
	Sway = { a = 6, s = 1.6, lo = 0, hi = 0 },
	Bob = { a = 0.6, s = 1.1, lo = 0, hi = 0 },
	Spin = { a = 0, s = 45, lo = 0, hi = 0 },
	Pulse = { a = 0, s = 2.4, lo = 0.15, hi = 0.75 },
	DriftCloud = { a = 0, s = 0, lo = 0, hi = 0 },
}

type Options = {
	tags: any, -- getTagged(tag) -> {Instance}; tagAdded/tagRemoved(tag) -> signals for streaming
	rbx: any?, -- CFrame/Vector3 factories (the real globals in game)
	step: any?, -- RunService.Heartbeat, or a manual pump in tests
	bulk: (({ any }, { any }) -> ())?, -- workspace:BulkMoveTo for the clouds
	bounds: { min: Ambience.Point, max: Ambience.Point }?,
	wind: Ambience.Point?,
	now: (() -> number)?,
}

local function attr(part: any, name: string, fallback: number): number
	local value = part:GetAttribute(name)
	return if type(value) == "number" then value else fallback
end

function Animator.start(options: Options)
	local rbx = options.rbx or { CFrame = CFrame, Vector3 = Vector3 }
	local wind = options.wind or { X = 3, Y = 0, Z = 0 }
	local bounds = options.bounds or Animator.DEFAULT_BOUNDS
	local tracked: { [any]: any } = {}
	local seeds, clock = 0, 0
	local self = {}

	-- Track a tagged part: capture its rest pose and cycle settings once, not per frame.
	function self.attach(part: any, tag: string)
		if not part:IsA("BasePart") then
			return
		end
		seeds += 1
		local d = DEFAULTS[tag]
		tracked[part] = {
			tag = tag,
			rest = part.CFrame,
			seed = attr(part, "phase", seeds * 1.618), -- a fixed phase keeps a set in step
			a = attr(part, "amplitude", d.a),
			s = attr(part, "speed", d.s),
			lo = attr(part, "low", d.lo),
			hi = attr(part, "high", d.hi),
		}
	end

	function self.detach(part: any)
		tracked[part] = nil
	end

	-- One frame: clouds wrap on the wind and move together (BulkMoveTo when wired), the
	-- cyclers rewrite their rest CFrame or transparency.
	function self.tick(dt: number)
		clock += dt
		local moved, cframes = {}, {}
		for part, state in tracked do
			if state.tag == "DriftCloud" then
				local p = Ambience.drift(part.CFrame.Position, wind, dt, bounds.min, bounds.max)
				table.insert(moved, part)
				table.insert(cframes, rbx.CFrame.new(p.X, p.Y, p.Z))
			elseif state.tag ~= "Pulse" then
				-- Moved by someone else since our last write (the server tilting an island in
				-- the Patchwork Sky, or its undo): that pose is the new rest.
				if state.last and part.CFrame ~= state.last then
					state.rest = part.CFrame
				end
				local pose
				if state.tag == "Spin" then
					local turn = math.rad(Ambience.spin(state.seed, clock, state.s))
					pose = state.rest * rbx.CFrame.Angles(0, turn, 0)
				elseif state.tag == "Sway" then
					local rock = math.rad(Ambience.sway(state.seed, clock, state.a, state.s))
					pose = state.rest * rbx.CFrame.Angles(0, 0, rock)
				else -- Bob
					pose = state.rest
						+ rbx.Vector3.yAxis * Ambience.bob(state.seed, clock, state.a, state.s)
				end
				part.CFrame = pose
				state.last = part.CFrame -- as the engine stored it
			else
				part.Transparency = Ambience.pulse(state.seed, clock, state.lo, state.hi, state.s)
			end
		end
		if #moved == 0 then
			return
		end
		if options.bulk then
			options.bulk(moved, cframes)
		else
			for i, part in moved do
				part.CFrame = cframes[i]
			end
		end
	end

	local bag = Cleanup.new()

	-- Attach every tagged part now and as it streams in, detach on stream-out, and pump
	-- `tick` from `step` (RunService.Heartbeat in game, a manual signal in tests).
	function self.mount()
		for _, tag in Animator.TAGS do
			for _, part in options.tags.getTagged(tag) do
				self.attach(part, tag)
			end
			if options.tags.tagAdded then
				bag:connect(options.tags.tagAdded(tag), function(part)
					self.attach(part, tag)
				end)
			end
			if options.tags.tagRemoved then
				bag:connect(options.tags.tagRemoved(tag), function(part)
					self.detach(part)
				end)
			end
		end
		if options.step then
			bag:connect(options.step, function(dt)
				self.tick(dt)
			end)
		end
		return self
	end

	function self.unmount()
		bag:clean()
	end
	return self
end

return Animator
