-- HatchMoves (#1140): the reveal's beats on the real HatchStage: rocking, the tear (rare
-- punch), a spinning single, a trio's grid, and stillness when motion is gated.
local roblox = require("@lune/roblox")
local HatchMoves = require("../templates/simulator/src/client/ui/HatchMoves")
local HatchStage = require("../templates/simulator/src/client/ui/HatchStage")
local HatchReveal = require("../templates/simulator/src/shared/HatchReveal")
local Theme = require("../templates/simulator/src/shared/Theme")
local function yes()
	return true
end
local function rig(enabled: boolean?)
	local log, layer =
		{ punch = 0, sfx = {}, turns = 0, dropped = 0, scales = {} }, roblox.Instance.new("Frame")
	local function bump(key: string)
		return function()
			log[key] += 1
		end
	end
	local stage = HatchStage.new({ rbx = roblox, theme = Theme, layer = layer, place = yes })
	local motion = {}
	function motion.scale(inst, preset)
		table.insert(log.scales, { inst = inst, preset = preset })
	end
	function motion.enabled()
		return enabled ~= false
	end
	function motion.tween(inst, _, goal)
		for k, v in goal do
			inst[k] = v
		end
	end
	local view = { show = yes, turn = bump("turns"), drop = bump("dropped") }
	local moves = HatchMoves.new({
		rbx = roblox,
		stage = stage,
		motion = motion,
		view = view,
		rules = HatchReveal,
		text = { ok = "Nice!" },
		portrait = yes,
		sfx = function(name)
			table.insert(log.sfx, name)
		end,
		punch = bump("punch"),
		cell = function()
			return roblox.Instance.new("TextButton")
		end,
	})
	return moves, stage, log
end
local function critter(rank: number): any
	return { id = "moth", name = `Moth{rank}`, word = "Rare", hex = "#2457a6", rank = rank, top = 5 }
end

return function(t)
	t.test("the egg rocks to one side, then the other", function()
		local moves, stage = rig()
		moves.set({ critter(1) }, critter(1), { 0.2, 0.15 })
		moves.frame("wobble", 0.1, 0, 0)
		local first = stage.egg.Rotation
		moves.frame("wobble", 0.275, 0, 0) -- halfway through the second swing
		t.expect(first > 0 and stage.egg.Rotation < 0, `{first} then {stage.egg.Rotation}`)
	end)

	t.test("the tear flies both halves off; only a rare tier punches the camera", function()
		local moves, stage, log = rig()
		moves.set({ critter(1) }, critter(1), {})
		moves.beat.tear()
		t.expect(stage.top.Rotation == HatchMoves.FLY.top[3] and log.sfx[1] == "hatch", "torn")
		t.expect(log.punch == 0, "a common hatch is no shake")
		moves.set({ critter(5) }, critter(5), {})
		moves.beat.tear()
		t.expect(log.punch == 1 and HatchMoves.rare(4, 5) and not HatchMoves.rare(1, 1), "rare")
	end)

	t.test("the countdown shows 3-2-1, shakes on each digit and hides by the tear", function()
		local moves, stage, log = rig()
		moves.set({ critter(5) }, critter(5), {}, 1.5)
		moves.beat.countdown()
		moves.frame("countdown", 0, 0, 0)
		t.expect(stage.count.Visible and stage.count.Text == "3" and log.punch == 1, "three")
		moves.frame("countdown", 0.6, 0.6, 0.1)
		t.expect(stage.count.Text == "2" and log.punch == 2, "two")
		moves.frame("countdown", 1.2, 1.2, 0.1)
		t.expect(stage.count.Text == "1" and log.punch == 3, "one")
		moves.beat.tear()
		t.expect(not stage.count.Visible, "hidden once the shell tears")
	end)

	t.test("one critter spins in the viewport; a trio fills the grid; clear drops both", function()
		local moves, stage, log = rig()
		moves.set({ critter(3) }, critter(3), {})
		moves.beat.reveal()
		moves.frame("hold", 0, 1, 0.5)
		t.expect(stage.art.Visible and not stage.glyph.Visible and not stage.egg.Visible, "art")
		local pop = log.scales[#log.scales]
		t.expect(pop.inst == stage.art and pop.preset == "burst", "the pop is on the bare critter")
		t.expect(log.turns == 1 and stage.skip.Text == "Nice!", "turning, with Nice centred below")
		local trio = { critter(3), critter(2), critter(1) }
		moves.set(trio, trio[1], {})
		moves.beat.reveal()
		t.expect(stage.grid.Visible and #stage.grid:GetChildren() == 4, "layout and 3 cells")
		moves.clear()
		t.expect(#stage.grid:GetChildren() == 1 and log.dropped == 1, "cells gone, view back")
	end)

	t.test("gated motion holds the egg and critter still", function()
		local moves, stage, log = rig(false)
		moves.set({ critter(2) }, critter(2), { 0.2 })
		moves.frame("wobble", 0.1, 0, 0.1)
		moves.frame("hold", 0, 1, 0.1)
		t.expect(stage.egg.Rotation == 0 and log.turns == 0)
	end)
end
