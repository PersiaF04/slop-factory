-- The Patchwork Climb HUD (#1756 O4): nil hides the cards and the strip; a sync shows
-- them. `checkpoint` of `of` flags light with a pop on each newly taken one, the clock
-- reads m:ss.t and goes warm past par, the Falls chip counts deaths and wobbles once per
-- new fall, the stars preview follows ObbyStage.stars, and "tower" names the floor.
local roblox = require("@lune/roblox")
local Theme = require("../templates/simulator/src/shared/Theme")
local Session = require("../templates/simulator/src/shared/MinigameSession")
local ObbyStage = require("../templates/simulator/src/shared/ObbyStage")

local function rig()
	local layer, fired = roblox.Instance.new("Frame"), {}
	local api = require("../templates/simulator/src/client/ui/ObbyHud").mount({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		motion = {
			scale = function(_, name: string)
				table.insert(fired, `scale:{name}`)
			end,
		},
		phone = true,
		Fit = { apply = function() end },
		slots = { stage = {}, timer = {}, pips = {} },
		layer = layer,
		ObbyStage = ObbyStage,
		text = Session.TEXT,
	} :: any)
	return api, layer, fired
end

local function hud(over: any?): any
	local base = { stage = 4, checkpoint = 3, of = 10, time = 83.45, deaths = 2, par = 90 }
	for k, v in over or {} do
		base[k] = v
	end
	return base
end

local function find(root: any, name: string): any
	return root:FindFirstChild(name, true)
end

return function(t)
	t.test("nil hides the cards and the flag strip; a sync shows them all", function()
		local api, layer = rig()
		api.render(hud())
		local on = layer.ObbyStage.Visible and layer.ObbyTimer.Visible and layer.ObbyPips.Visible
		t.expect(on, "all three show on a sync")
		api.render(nil)
		on = layer.ObbyStage.Visible or layer.ObbyTimer.Visible or layer.ObbyPips.Visible
		t.expect(not on, "nil hides them all")
	end)

	t.test("`of` pips build, `checkpoint` of them lit; each new pip pops once", function()
		local api, layer, fired = rig()
		api.render(hud())
		local pips, accent = layer.ObbyPips, roblox.Color3.fromHex(Theme.base.accent)
		t.expect(pips.Pip1 and pips.Pip10 and pips:FindFirstChild("Pip11") == nil, "10 pips")
		local list = pips:FindFirstChildOfClass("UIListLayout")
		t.expect(
			list.SortOrder == roblox.Enum.SortOrder.LayoutOrder and pips.Pip10.LayoutOrder == 10,
			"in order, not by name"
		)
		local pip3, pip4 = pips.Pip3.Flag, pips.Pip4.Flag
		t.expect(
			pip4:FindFirstChildOfClass("UIAspectRatioConstraint").AspectRatio == 1,
			"the dot is square in any cell"
		)
		t.expect(
			pip3.BackgroundTransparency == 0 and pip3.BackgroundColor3 == accent,
			"the 3rd lit"
		)
		t.expect(pip4.BackgroundTransparency == 1, "the 4th still an ink outline")
		t.expect(pip4:FindFirstChildOfClass("UIStroke") ~= nil, "the outline itself")
		t.expect(table.find(fired, "scale:pulse") ~= nil, "taken pips popped in")
		table.clear(fired)
		api.render(hud({ checkpoint = 4 }))
		t.expect(pip4.BackgroundTransparency == 0, "the 4th lights on the sync")
		t.expect(pip4.BackgroundColor3 == accent, "and fills accent")
		local pops = 0
		for _, f in fired do
			pops += if f == "scale:pulse" then 1 else 0
		end
		t.expect(pops == 1, "only the newly lit pip pops")
	end)

	t.test("the clock reads m:ss.t and goes warm once past par", function()
		local api, layer = rig()
		api.render(hud())
		local clockLine = find(layer.ObbyTimer, "Clock")
		t.expect(clockLine.Text == "1:23.4", `clock was {clockLine.Text}`)
		t.expect(find(layer.ObbyTimer, "Par").Text == "par 1:30", "the par marker")
		local ink = roblox.Color3.fromHex(Theme.textOn(Theme.base, "paper"))
		t.expect(clockLine.TextColor3 == ink, "ink while under par")
		api.render(hud({ time = 91 }))
		local warm = roblox.Color3.fromHex(Theme.base.accent)
		t.expect(clockLine.TextColor3 == warm, "warm once past par")
		api.render(hud({ time = 20 }))
		t.expect(clockLine.TextColor3 == ink, "and back to ink")
	end)

	t.test("the Falls chip counts deaths and wobbles once per new fall", function()
		local api, layer, fired = rig()
		api.render(hud())
		t.expect(find(layer.ObbyStage, "Count").Text == "Falls 2", "the falls count")
		t.expect(not table.find(fired, "scale:rock"), "no wobble on the first sync")
		api.render(hud({ deaths = 3 }))
		t.expect(find(layer.ObbyStage, "Count").Text == "Falls 3", "the count climbs")
		t.expect(table.find(fired, "scale:rock") ~= nil, "the new fall wobbled it")
		table.clear(fired)
		api.render(hud({ deaths = 3 }))
		t.expect(not table.find(fired, "scale:rock"), "same count: no second wobble")
	end)

	t.test("the stars preview follows ObbyStage.stars with the live time and deaths", function()
		local api, layer = rig()
		local premium, ink =
			roblox.Color3.fromHex(Theme.base.premium), roblox.Color3.fromHex(Theme.base.ink)
		local function lit(): number
			local n = 0
			for i = 1, 3 do
				n += if find(layer.ObbyStage, `Star{i}`).TextColor3 == premium then 1 else 0
			end
			return n
		end
		api.render(hud({ time = 50, deaths = 1 }))
		t.expect(ObbyStage.stars({ par = 90 } :: any, 50, 1) == 3, "3-star pace")
		t.expect(lit() == 3, "3 stars lit")
		api.render(hud({ time = 100, deaths = 2 }))
		t.expect(ObbyStage.stars({ par = 90 } :: any, 100, 2) == 2, "2-star pace")
		t.expect(lit() == 2, "2 stars lit")
		api.render(hud({ time = 200, deaths = 9 }))
		t.expect(lit() == 1, "down to 1")
		local star3 = find(layer.ObbyStage, "Star3")
		t.expect(
			star3.Text == Session.TEXT.starDim and star3.TextColor3 == ink,
			"the dropped star is the ink outline"
		)
	end)

	t.test("the stage label names the climb, or the tower floor when the Sync says so", function()
		local api, layer = rig()
		api.render(hud())
		local name = find(layer.ObbyStage, "Name")
		t.expect(name.Text == "Stage 4", "the stage line")
		t.expect(name.TextSize == Theme.size("heading", true), "at heading size")
		api.render(hud({ stage = 12 }), "tower")
		t.expect(name.Text == "Tower floor 12", "the floor line")
	end)
end
