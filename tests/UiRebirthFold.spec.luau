-- RebirthFold card (#1145): the rebirth ceremony under the Lune roblox fake — folded shut and
-- stamped live in one leased CanvasGroup (given back), held still when gated, played without a
-- group, and a newer rebirth retargeting the card.
local roblox = require("@lune/roblox")
local Card = require("../templates/simulator/src/client/ui/RebirthFold")
local RebirthFold = require("../templates/simulator/src/shared/RebirthFold")
local Theme = require("../templates/simulator/src/shared/Theme")

-- A fake env: tweens land at once, beats queue until step(), `groups` CanvasGroups to lease.
local function rig(live: boolean, groups: number)
	local queue, log = {}, { leased = 0, released = 0, punches = 0, scaled = {} }
	local motion = {
		enabled = function()
			return live
		end,
		tween = function(inst: any, _: string, goal: any)
			for k, v in goal do
				inst[k] = v
			end
		end,
		scaleOf = function()
			return {} -- the card only sets its Scale
		end,
		scale = function(_, name: string)
			table.insert(log.scaled, name)
		end,
	}
	local fx = {
		lease = function()
			groups -= 1
			log.leased += if groups >= 0 then 1 else 0
			return if groups >= 0 then roblox.Instance.new("CanvasGroup") else nil
		end,
		release = function(g: any)
			g.Parent, groups, log.released = nil, groups + 1, log.released + 1
		end,
	}
	local camera = {
		punch = function()
			log.punches += 1
		end,
	}
	local env =
		{ rbx = roblox, motion = motion, fx = fx, camera = camera, connect = function() end }
	function env.delay(_, fn: () -> ())
		table.insert(queue, fn)
	end
	local card = Card.new(env, { theme = Theme, rules = RebirthFold, phone = true })
	return card, function() -- the next queued beat
		table.remove(queue, 1)()
	end, log, queue
end

local PLAN = RebirthFold.plan({ to = 4, multiplier = "3.5", currency = "Wind", perk = "Gale" })

local function seen(root: any): { [string]: boolean }
	local out = {}
	for _, d in root:GetDescendants() do
		local at = d
		while d:IsA("TextLabel") and at ~= root and at.Visible do
			at = at.Parent
		end
		out[if at == root then d.Text else ""] = true
	end
	return out
end

local function shut(root: any): number
	local n = 0
	for _, d in root:GetDescendants() do
		n += if d:FindFirstChildOfClass("UIGradient") and d.Size.Y.Scale == 0.5 then 1 else 0
	end
	return n
end

return function(t)
	t.test("live: fold shut, stamp with a punch, line, unfold, give the group back", function()
		local c, step, log = rig(true, 1)
		c.play(PLAN)
		t.expect(
			shut(c.root) == 2 and log.leased == 1 and c.root:FindFirstChildOfClass("CanvasGroup")
		)
		t.expect(not seen(c.root)["x3.5"], "the face waits for the halves to meet")
		step() -- the stamp
		local s = seen(c.root)
		t.expect(s["Rebirth 4!"] and s["x3.5"] and s["New: Gale"] and not s["Wind earned x3.5"])
		t.expect(log.punches == 1 and log.scaled[1] == "stamp", "the stamp slams with a punch")
		step() -- the line
		t.expect(seen(c.root)["Wind earned x3.5"], "the line lands")
		step() -- unfold
		t.expect(shut(c.root) == 0, "unfolded")
		step() -- done
		t.expect(not c.root.Visible and log.released == 1, "the group goes back")
	end)

	t.test("gated: the closed sheet held still, no juice, then lifted", function()
		local c, step, log, queue = rig(false, 1)
		local unbound = false
		c.play(PLAN, function()
			return function()
				unbound = true
			end
		end)
		local s = seen(c.root)
		t.expect(shut(c.root) == 2 and s["x3.5"] and s["Wind earned x3.5"], "still and readable")
		t.expect(#queue == 1 and log.punches == 0 and #log.scaled == 0, "one hold, no juice")
		step()
		t.expect(not c.root.Visible and log.released == 1 and unbound, "lifted, skip unbound")
	end)

	t.test("no CanvasGroup to lease: it still plays, and hides its face to unfold", function()
		local c, step, log = rig(true, 0)
		c.play(PLAN)
		step()
		step()
		step() -- unfold
		t.expect(
			c.root.Visible and log.leased == 0 and not seen(c.root)["x3.5"],
			"no floating face"
		)
		step()
		t.expect(not c.root.Visible and log.released == 0, "done")
	end)

	t.test("a newer rebirth retargets; the old beats never fire", function()
		local c, step, log = rig(true, 2)
		c.play(PLAN)
		c.play(RebirthFold.plan({ to = 5, multiplier = "4", currency = "Wind" }))
		t.expect(log.leased == 2 and log.released == 1, "the first group went back")
		for _ = 1, 4 do
			step() -- the first play's beats: cancelled
		end
		t.expect(c.root.Visible and log.punches == 0, "still playing the newest")
		step() -- the newest's stamp
		local s = seen(c.root)
		t.expect(s["x4"] and s["Rebirth 5!"] and not s["New: Gale"], "newest words only")
		c.skip()
		t.expect(not c.root.Visible and log.released == 2, "skip gives the group back")
	end)
end
