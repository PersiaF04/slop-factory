-- ActionTile (#1206): a paper tile with its medallion, label, 44 pt floor and a dot that pops
-- only on news.
local FakeUi = require("./FakeUi")
local ActionTile = require("../templates/simulator/src/client/ui/ActionTile")
local Rules = require("../templates/simulator/src/shared/ActionStack")
local Theme = require("../templates/simulator/src/shared/Theme")
local Icons = require("../templates/simulator/src/shared/Icons")
local IconArt = require("../templates/simulator/src/client/ui/IconArt")

local function rig()
	local rbx, made = FakeUi.world()
	local log = { pulses = 0, pressed = 0 }
	local motion = {
		enabled = function()
			return false
		end,
		tween = function(inst: any, _: string, goal: any)
			for k, v in goal do
				inst[k] = v
			end
		end,
		scale = function()
			log.pulses += 1
		end,
		press = function()
			log.pressed += 1
			return function() end
		end,
	}
	local deps = {
		rbx = rbx,
		motion = motion,
		theme = Theme,
		icons = Icons,
		iconArt = IconArt,
		rules = Rules,
		minText = 14,
		phone = true,
	}
	return deps, log, made
end

return function(t)
	t.test("a paper face over kraft, its medallion and label, a 44 pt floor", function()
		local deps, log, made = rig()
		local taps = 0
		local tile = ActionTile.new(deps, "journey", "Journey", function()
			taps += 1
		end)
		t.expect(tile.order == 4 and tile.wrap.Name == "journey", "in ORDER, under Friends")
		-- Each tile its own bright face since Persia's 12-27 "more life" round (was paper).
		t.expect(tile.face.BackgroundColor3 == deps.rbx.Color3.fromHex(ActionTile.HUE.journey))
		-- Flat: no drop shadow under the tile (Persia, 12-27: "genuine ai slop").
		t.expect(not tile.wrap:FindFirstChild("Shadow") and tile.icon.frame.Parent == tile.face)
		t.expect(tile.label.Text == "Journey" and tile.label.TextSize >= 14, "label at 14+")
		local floor = FakeUi.all(made, "UISizeConstraint")[1]
		t.expect(floor.MinSize.X >= 44 and floor.MinSize.Y >= 44, "44 pt hit area")
		t.expect(tile.face.Selectable and log.pressed == 1, "gamepad-selectable, pressable")
		tile.face.Activated:Fire()
		t.expect(taps == 1, "a tap reaches its handler")
		t.expect(not pcall(ActionTile.new, deps, "shop", "Shop", function() end), "unknown fails")
	end)

	t.test("a dot shows its count, pops only on news, and hides at zero", function()
		local deps, log = rig()
		local tile = ActionTile.new(deps, "quests", "Quests", function() end)
		local dot = tile.wrap:FindFirstChild("Dot")
		local before = log.pulses
		tile.dot(3)
		t.expect(dot.Visible and dot.Text == "3" and log.pulses == before + 1, "pops in")
		tile.dot(3)
		t.expect(log.pulses == before + 1, "the same count does not pop again")
		tile.dot(12)
		t.expect(dot.Text == "9+" and log.pulses == before + 2, "capped, and pops")
		tile.dot(true)
		t.expect(dot.Text == "!", "a flag")
		tile.dot(0)
		t.expect(not dot.Visible and dot.Text == "", "hidden at zero")
	end)
end
