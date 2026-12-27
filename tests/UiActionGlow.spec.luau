-- ActionGlow (#1206): Rebirth's tile fills toward its cost, then glows gold and breathes only
-- while ready and motion is on.
local FakeUi = require("./FakeUi")
local ActionGlow = require("../templates/simulator/src/client/ui/ActionGlow")
local ActionTile = require("../templates/simulator/src/client/ui/ActionTile")
local Rules = require("../templates/simulator/src/shared/ActionStack")
local Theme = require("../templates/simulator/src/shared/Theme")
local Icons = require("../templates/simulator/src/shared/Icons")
local IconArt = require("../templates/simulator/src/client/ui/IconArt")

local function rig(enabled: boolean)
	local rbx = FakeUi.world()
	local log = { delays = {} :: { any }, bumps = 0 }
	local motion = {
		enabled = function()
			return enabled
		end,
		tween = function(inst: any, _: string, goal: any)
			for k, v in goal do
				inst[k] = v
			end
		end,
		scale = function()
			log.bumps += 1
		end,
		press = function()
			return function() end
		end,
	}
	local tileDeps = { rbx = rbx, motion = motion, theme = Theme, icons = Icons }
	tileDeps.iconArt, tileDeps.rules, tileDeps.minText = IconArt, Rules, 14
	local tile = ActionTile.new(tileDeps :: any, "rebirth", "Rebirth", function() end)
	local glow = ActionGlow.attach({
		rbx = rbx,
		motion = motion,
		theme = Theme,
		delay = function(_, fn, ...)
			table.insert(log.delays, { fn, ... })
		end,
		beat = 0.6,
	}, tile)
	return glow, tile, log, rbx
end

local function step(log: any, i: number)
	local s = log.delays[i]
	s[1](s[2], s[3])
end

return function(t)
	t.test("fills toward the cost, then glows gold and breathes while ready", function()
		local glow, tile, log, rbx = rig(true)
		glow.set(Rules.rebirth(1000, 400))
		t.expect(math.abs(glow.fill.Size.X.Scale - 0.4) < 1e-6, "40% filled")
		t.expect(glow.halo.BackgroundTransparency == 1 and #log.delays == 0, "no glow yet")
		local bumps = log.bumps
		glow.set(Rules.rebirth(1000, 1200))
		t.expect(tile.rim.Color == rbx.Color3.fromHex(Theme.base.premium), "the rim turns gold")
		t.expect(tile.rim.Thickness == Theme.stroke.bold and log.bumps > bumps, "bold, bumped")
		t.expect(glow.halo.BackgroundTransparency == ActionGlow.BREATH[2], "breathes out")
		t.expect(#log.delays == 1, "one breath, then a delay")
		step(log, 1)
		t.expect(glow.halo.BackgroundTransparency == ActionGlow.BREATH[1] and #log.delays == 2)
		glow.set(true, 1)
		t.expect(#log.delays == 2, "staying ready does not start a second chain")
		glow.set(Rules.rebirth(1000, 100))
		step(log, 2)
		t.expect(#log.delays == 2 and glow.halo.BackgroundTransparency == 1, "stops when spent")
		t.expect(tile.rim.Color == rbx.Color3.fromHex(Theme.base.ink), "the rim goes back to ink")
	end)

	t.test("a stale chain from an earlier glow never doubles the breath", function()
		local glow, _, log = rig(true)
		glow.set(true, 1)
		glow.set(false, 0.5)
		glow.set(true, 1)
		step(log, 1) -- the first chain's delay lands after the second started
		t.expect(#log.delays == 2, "only the live chain continues")
	end)

	t.test("reduced motion: the halo holds lit and never chains", function()
		local glow, _, log = rig(false)
		glow.set(true, 1)
		t.expect(glow.halo.BackgroundTransparency == ActionGlow.BREATH[1], "lit")
		t.expect(#log.delays == 0, "no breathing")
	end)
end
