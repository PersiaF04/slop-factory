-- SkyGrade (#1142): band 1 keeps the place's own Atmosphere, higher bands ease toward their
-- grade, space toward ink; a look the server changed since is the new base, our own float32
-- read-back is not, and a grade cut short by the next keeps the base it started from.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local SkyBands = require("../templates/simulator/src/shared/SkyBands")
local SkyGrade = require("../templates/simulator/src/client/ui/SkyGrade")

local c3 = roblox.Color3.new

local function rig(snap: boolean)
	local bands = SkyBands.list(luau.load(fs.readFile("games/kite-rush/Config.luau"))())
	local air = { Color = c3(0.8, 0.85, 0.9), Decay = c3(0.6, 0.7, 0.8), Density = 0.3 }
	local lighting = {
		FindFirstChildWhichIsA = function()
			return air
		end,
		FindFirstChild = function()
			return nil -- no place-owned ZoneGrade
		end,
	}
	local played = {}
	local motion = {
		tween = function(inst, name, goal)
			assert(name == "grade", name)
			local tw: any = { goal = goal, Completed = {} }
			function tw.Completed.Once(_, fn)
				tw.done = fn
			end
			function tw.finish()
				for k, v in goal do
					inst[k] = if type(v) == "number" then v + 1e-5 else v -- float32 read-back
				end
				if tw.done then
					tw.done()
				end
			end
			table.insert(played, tw)
			if snap then -- Motion's gate: set at once, no tween
				tw.finish()
				return nil
			end
			return tw
		end,
	}
	local grade = SkyGrade.new({
		motion = motion,
		lighting = lighting,
		Color3 = roblox.Color3,
		bands = bands,
		grade = SkyBands.grade,
	})
	return grade, air, played, bands
end

return function(t)
	t.test("band 1 keeps the place's look; higher bands deepen, space goes dark", function()
		local grade, air, played, bands = rig(true)
		local start = air.Color
		grade.to(1)
		t.expect(played[1].goal.Color == start and math.abs(air.Density - 0.3) < 1e-3, "kept")
		grade.to(4)
		t.expect(air.Color.R < start.R and air.Density < 0.3, "deeper blue, thinner air")
		grade.to(#bands)
		local top = air.Color
		t.expect(top.R + top.G + top.B < 0.6 and air.Density < 0.15, "space is near black")
		grade.to(1)
		t.expect(air.Color == start and math.abs(air.Density - 0.3) < 1e-3, "back to the base")
	end)

	t.test("a look the server changed is the new base; a cut-short grade keeps the old", function()
		local grade, air, played = rig(false)
		grade.to(3)
		played[1].finish()
		local storm = c3(0.4, 0.2, 0.5)
		air.Color = storm -- the weekend storm replicates in
		grade.to(1)
		t.expect(played[2].goal.Color == storm, "the storm is the place's look now")
		grade.to(5) -- before grade 2 settles: the base is still the storm
		played[2].done()
		air.Color = c3(0.1, 0.1, 0.1) -- a mid-tween value, not a server change
		grade.to(1)
		t.expect(played[4].goal.Color == storm, "the base kept through a cut-short grade")
	end)

	t.test("stands down where the place grades its own zones", function()
		local grade, _, played = rig(true)
		local owned = SkyGrade.new({
			motion = { tween = error },
			lighting = {
				FindFirstChildWhichIsA = function()
					return {}
				end,
				FindFirstChild = function(_, name)
					return name == SkyGrade.OWNED
				end,
			},
			Color3 = roblox.Color3,
			bands = {},
			grade = SkyBands.grade,
		})
		owned.to(3) -- would raise through motion.tween if it wrote anything
		grade.to(2)
		t.expect(#played == 1, "and still grades where it doesn't")
	end)
end
