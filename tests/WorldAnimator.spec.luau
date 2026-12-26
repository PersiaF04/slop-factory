-- Ambience animator (#777): tagged BaseParts cycle each tick — Sway/Spin/Bob offset the
-- rest CFrame, Pulse oscillates transparency, DriftCloud wraps inside bounds and moves
-- in bulk, and mount attaches parts as the tag signals fire.
local roblox = require("@lune/roblox")
local Animator = require("../packages/framework/src/world/Animator")

local function signal()
	local c = {}
	return {
		Connect = function(_, fn)
			c.fn = fn
			return { Disconnect = function() end }
		end,
	},
		c
end

local function part()
	local p = roblox.Instance.new("Part")
	p.CFrame = roblox.CFrame.new(5, 5, 5)
	return p
end

-- A rig with recording fakes: `moves` collects BulkMoveTo batches, `added`/`removed`
-- hold the per-tag streaming signals for tests to fire by hand.
local function rig(tagged: { [string]: { any } })
	local out = { moves = {}, added = {}, removed = {} }
	local b = Animator.start({
		rbx = roblox,
		tags = {
			getTagged = function(tag)
				return tagged[tag] or {}
			end,
			tagAdded = function(tag)
				local s
				s, out.added[tag] = signal()
				return s
			end,
			tagRemoved = function(tag)
				local s
				s, out.removed[tag] = signal()
				return s
			end,
		},
		bounds = { min = { X = 0, Y = 0, Z = 0 }, max = { X = 10, Y = 10, Z = 10 } },
		wind = { X = 4, Y = 0, Z = 0 },
		bulk = function(parts, cframes)
			table.insert(out.moves, { parts, cframes })
		end,
	})
	return b, out
end

return function(t)
	t.test("Sway, Spin and Bob offset the rest CFrame", function()
		local b = rig({})
		for _, tag in { "Sway", "Spin", "Bob" } do
			local p = part()
			b.attach(p, tag)
			b.tick(0.5)
			t.expect(p.CFrame ~= roblox.CFrame.new(5, 5, 5), `{tag} left its rest pose`)
			if tag == "Bob" then
				t.expect(p.CFrame.X == 5 and p.CFrame.Z == 5, "Bob moves vertically only")
			end
		end
	end)

	t.test("Pulse stays inside its low/high transparency", function()
		local b = rig({})
		local p = part()
		b.attach(p, "Pulse")
		for _ = 1, 4 do
			b.tick(0.3)
			t.expect(p.Transparency >= 0.15 and p.Transparency <= 0.75, "pulse in bounds")
		end
	end)

	t.test("a DriftCloud wraps at the bounds edge and moves in bulk", function()
		local b, out = rig({})
		local cloud = part()
		cloud.CFrame = roblox.CFrame.new(9, 5, 5)
		b.attach(cloud, "DriftCloud")
		b.tick(1)
		t.expect(out.moves[1][1][1] == cloud, "cloud moved through BulkMoveTo")
		t.expect(out.moves[1][2][1].Position.X < 4, "wrapped past the far edge")
	end)

	t.test("mount attaches now, on stream-in, and drops on stream-out", function()
		local present = part()
		local b, out = rig({ Sway = { present } })
		b.mount()
		b.tick(0.5)
		t.expect(present.CFrame ~= roblox.CFrame.new(5, 5, 5), "present part attached")
		local late = part()
		out.added.Sway.fn(late)
		b.tick(0.5)
		t.expect(late.CFrame ~= roblox.CFrame.new(5, 5, 5), "streamed-in part attached")
		out.removed.Sway.fn(present)
		local frozen = present.CFrame
		b.tick(0.5)
		t.expect(present.CFrame == frozen, "streamed-out part untracked")
	end)
end
