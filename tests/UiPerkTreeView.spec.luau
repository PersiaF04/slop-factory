-- PerkTreeView (#1179): PerkKite kites on PerkStrings strings in a sideways-panning strip,
-- under the Lune roblox fake with fake motion, FxPool and taps.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local PerkTree = require("../templates/simulator/src/shared/PerkTree")
local Theme = require("../templates/simulator/src/shared/Theme")
local ui = "../templates/simulator/src/client/ui/"
local PerkKite, PerkStrings = require(ui .. "PerkKite"), require(ui .. "PerkStrings")
local PerkTreeView = require(ui .. "PerkTreeView")

-- The view at `levels` (kept live, so a spec can raise one) and `gems`.
local function rig(levels: { [string]: number }, gems: number)
	local seen = { picked = {}, taps = {}, pulses = 0 }
	local function noop() end
	local view = PerkTreeView.new({
		rbx = roblox,
		theme = Theme,
		tree = PerkTree,
		kite = PerkKite,
		strings = PerkStrings,
		motion = {
			press = function()
				return noop
			end,
			enabled = function()
				return false
			end,
			scale = function()
				seen.pulses += 1
			end,
		},
		fx = {},
		onSelect = function(node, detail)
			table.insert(seen.picked, { id = node.id, detail = detail })
		end,
		onTap = function(button, fn)
			seen.taps[button.Label.Text] = fn
			return function()
				seen.taps[button.Label.Text] = nil
			end
		end,
		balance = function()
			return gems
		end,
		level = function(id)
			return levels[id] or 0
		end,
		abbreviate = tostring,
	}, Config)
	return view, seen
end

return function(t)
	t.test("one kite per perk on its grid spot in a strip that pans sideways", function()
		local view, seen = rig({}, 0)
		t.expect(view.frame.ScrollingDirection == roblox.Enum.ScrollingDirection.X, "pans sideways")
		local count = 0
		for _ in seen.taps do
			count += 1
		end
		t.expect(count == #PerkTree.nodes(Config), `{count} kites`)
		local gust, eye = view.frame.gust.Position.X.Offset, view.frame.eye.Position.X.Offset
		t.expect(eye > gust and view.frame.CanvasSize.X.Offset > eye, "the top of the tree is last")
		local last = seen.picked[#seen.picked]
		t.expect(last.id == "gust" and last.detail.button == "Need 10 more Gems", "root selected")
	end)

	t.test("tapping a kite selects it; a level the server grants bursts that kite", function()
		local levels = { gust = 1 }
		local view, seen = rig(levels, 500)
		seen.taps.Tailwind()
		local last = seen.picked[#seen.picked]
		t.expect(view.selected().id == "tailwind" and last.detail.button == "Upgrade: 30 Gems")
		view.refresh()
		t.expect(seen.pulses == 0, "no burst without a new level")
		levels.tailwind = 1
		view.refresh()
		t.expect(seen.pulses == 1, "the granted kite pulses once")
		view.destroy()
		t.expect(next(seen.taps) == nil, "destroy disconnects every tap")
	end)
end
