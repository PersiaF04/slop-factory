-- WindLauncher behaviour (#777): a launcher resolves its tagged WindTarget, flings the
-- player along the computed arc on a 2 s cooldown, and the landing is validated once the
-- flight window closes — a stopped arrival counts, interference does not.
local Behaviours = require("../packages/framework/src/world/Behaviours")

local function part(attrs: { [string]: any })
	attrs.Position = attrs.Position or { X = 0, Y = 0, Z = 0 }
	attrs.GetAttribute = function(_, name)
		return attrs[name]
	end
	return attrs
end

local function playerAt(position: { [string]: number })
	local root = { Position = position, AssemblyLinearVelocity = { X = 0, Y = 0, Z = 0 } }
	local character = {
		FindFirstChild = function(_, name)
			return if name == "HumanoidRootPart" then root else nil
		end,
	}
	return { Character = character }, root
end

-- A rig with a controllable clock and queued delays: no tags wired, launches are driven
-- by hand with an explicit target list.
local function clocked()
	local clock, queued = { t = 0 }, {}
	local b = Behaviours.start({
		tags = {
			getTagged = function()
				return {}
			end,
		},
		players = {},
		now = function()
			return clock.t
		end,
		delay = function(_, fn)
			table.insert(queued, fn)
		end,
	})
	return b, clock, queued
end

return function(t)
	t.test("out and home targets resolve to their tagged WindTarget", function()
		local targets = { part({ id = "out:2" }), part({ home = "3" }) }
		t.expect(Behaviours.resolveTarget(targets, "out:2") == targets[1], "id match")
		t.expect(Behaviours.resolveTarget(targets, "home:3") == targets[2], "home match")
		t.expect(Behaviours.resolveTarget(targets, "out:9") == nil, "no target, no launch")
	end)

	t.test("a launch flings on the arc, cools down, and validates its landing", function()
		local b, clock, queued = clocked()
		local player, root = playerAt({ X = 0, Y = 10, Z = 0 })
		local launcher = part({ target = "out:1" })
		local target = part({ id = "out:1", Position = { X = 30, Y = 10, Z = 0 } })
		t.expect(b.launch(player, launcher, { target }), "first touch launches")
		t.expect(root.AssemblyLinearVelocity.X > 0, "flung toward the target")
		t.expect(root.AssemblyLinearVelocity.Y > 0, "arc climbs")
		t.expect(#queued == 1, "a landing check is scheduled")
		t.expect(not b.launch(player, launcher, { target }), "second touch inside 2 s ignored")
		queued[1]() -- the scheduled check fires with the player still at the pad
		root.Position = { X = 32, Y = 11, Z = 2 }
		clock.t = 3 -- past the 2 s cooldown
		t.expect(b.launch(player, launcher, { target }), "launch again after the cooldown")
		t.expect(queued[2](), "arrival inside the radius counts")
		t.expect(root.AssemblyLinearVelocity.X == 0, "momentum damped on a clean landing")
		t.expect(not b.validate(player), "a spent flight validates once")
	end)
end
