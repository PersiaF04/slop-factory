-- LevelUp card (#1185): the level-up card under the Lune roblox fake — built once and hidden,
-- filled from a LevelUp.plan with fixed-size phone text, then played: gated and live, pooled
-- confetti given back, skip, and a newer climb retargeting the card.
local roblox = require("@lune/roblox")
local Card = require("../templates/simulator/src/client/ui/LevelUp")
local LevelUp = require("../templates/simulator/src/shared/LevelUp")
local Theme = require("../templates/simulator/src/shared/Theme")

-- A fake env: tweens land at once, beats queue until run(), the tap handler is captured.
local function rig(live: boolean)
	local queue, pool, tapped = {}, { leased = {}, released = {} }, nil
	local motion = {
		enabled = function()
			return live
		end,
		tween = function(inst: any, _: string, goal: any)
			for k, v in goal do
				inst[k] = v
			end
		end,
		scaleOf = function(gui: any)
			local s = gui:FindFirstChild("MotionScale") or roblox.Instance.new("UIScale")
			s.Name, s.Parent = "MotionScale", gui
			return s
		end,
		close = function(_, done: () -> ())
			done()
		end,
	}
	local fx = {
		lease = function()
			local piece = roblox.Instance.new("ImageLabel")
			table.insert(pool.leased, piece)
			return piece
		end,
		release = function(piece: any)
			piece.Parent = nil
			table.insert(pool.released, piece)
		end,
	}
	local env = {
		rbx = roblox,
		motion = motion,
		fx = fx,
		delay = function(_, fn: () -> ())
			table.insert(queue, fn)
		end,
		connect = function(_, fn: () -> ())
			tapped = fn
		end,
	}
	local card = Card.new(env, { theme = Theme, rules = LevelUp, phone = true })
	local function run() -- every queued beat, and the beats those queue
		while #queue > 0 do
			table.remove(queue, 1)()
		end
	end
	return card, run, pool, function()
		return tapped
	end
end

local function plan(from: number, to: number): any
	local tiers = { { at = 0, name = "Paper Diamond" }, { at = 5, name = "Box Kite" } }
	return LevelUp.plan({
		from = from,
		to = to,
		bonus = 0.2,
		every = 5,
		currency = "Breeze",
		tiers = tiers,
	})
end

-- The visible labels' text; every one a fixed size, at least 14 on a phone.
local function labels(root: any): { [string]: boolean }
	local seen = {}
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") and d.Visible then
			seen[d.Text] = true
			assert(d.TextScaled ~= true and d.TextSize >= 14, "fixed phone text, 14 and up")
		end
	end
	return seen
end

return function(t)
	local function card()
		return (rig(true))
	end

	t.test("built once and hidden: a text-free ImageButton with a 44 pt floor", function()
		local c, _, _, tapped = rig(true)
		t.expect(c.root.ClassName == "ImageButton" and not c.root.Visible)
		t.expect(tapped() == c.skip, "the card itself is the skip target")
		local floor = c.root:FindFirstChildOfClass("UISizeConstraint") :: any
		t.expect(floor and floor.MinSize.X >= 44 and floor.MinSize.Y >= 44)
	end)

	t.test("a milestone climb shows badge, ribbon, kicker and both chips", function()
		local c = card()
		c.show(plan(3, 5))
		local seen = labels(c.root)
		t.expect(c.root.Visible and seen["6"] and seen["Level 6"] and seen["Milestone!"])
		t.expect(seen["+40% Breeze per tap"] and seen["New kite: Box Kite"])
	end)

	t.test("a plain climb: no kicker, one chip; refilling keeps no stale text", function()
		local c = card()
		c.show(plan(3, 5))
		c.show(plan(6, 7))
		local seen = labels(c.root)
		t.expect(seen["Level 8"] and seen["+20% Breeze per tap"])
		t.expect(not seen["Milestone!"] and not seen["New kite: Box Kite"] and not seen["Level 6"])
	end)

	t.test("gated: no confetti, the card held still, then folded and unbound", function()
		local c, run, pool = rig(false)
		local unbound = false
		c.play(plan(3, 5), function()
			return function()
				unbound = true
			end
		end)
		t.expect(c.root.Visible and labels(c.root)["Level 6"])
		run()
		t.expect(#pool.leased == 0, "no confetti under reduced motion")
		t.expect(not c.root.Visible and unbound, "folded away and the skip unbound")
	end)

	t.test("live: confetti from the pool, every fleck back unrotated on a tap", function()
		local c, run, pool, tapped = rig(true)
		c.play(plan(1, 2))
		run()
		t.expect(#pool.leased == LevelUp.CONFETTI.normal, `{#pool.leased} flecks`)
		t.expect(not c.root.Visible and #pool.released == #pool.leased, "folded, all given back")
		c.play(plan(4, 5))
		tapped()()
		t.expect(not c.root.Visible and #pool.released == #pool.leased, "a tap skips mid-play")
		for _, piece in pool.released do
			t.expect(piece.Rotation == 0)
		end
	end)

	t.test("a newer climb retargets the card; the old beats do nothing", function()
		local c, run = rig(true)
		c.play(plan(1, 2))
		c.play(plan(2, 3))
		t.expect(labels(c.root)["Level 4"], "the newest level")
		run()
		t.expect(not c.root.Visible, "one fold, from the newest play")
	end)
end
