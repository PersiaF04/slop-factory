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
local function colour(root: any, name: string): any
	return find(root, name).BackgroundColor3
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

	t.test("`of` flags build, `checkpoint` of them lit; each new flag pops once", function()
		local api, layer, fired = rig()
		api.render(hud())
		local pips, accent, kraft =
			layer.ObbyPips,
			roblox.Color3.fromHex(Theme.base.accent),
			roblox.Color3.fromHex(Theme.base.kraft)
		t.expect(pips.Pip1 and pips.Pip10 and pips:FindFirstChild("Pip11") == nil, "10 pips")
		t.expect(colour(pips.Pip3, "Flag") == accent, "the 3rd flag lit")
		t.expect(colour(pips.Pip4, "Flag") == kraft, "the 4th still unlit")
		t.expect(table.find(fired, "scale:pulse") ~= nil, "taken flags popped in")
		table.clear(fired)
		api.render(hud({ checkpoint = 4 }))
		t.expect(pips.Pip4.Flag.BackgroundColor3 == accent, "the 4th lights on the sync")
		local pops = 0
		for _, f in fired do
			pops += if f == "scale:pulse" then 1 else 0
		end
		t.expect(pops == 1, "only the newly lit flag pops")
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
		local premium, kraft =
			roblox.Color3.fromHex(Theme.base.premium), roblox.Color3.fromHex(Theme.base.kraft)
		local function lit(): number
			local n = 0
			for i = 1, 3 do
				n += if find(layer.ObbyTimer, `Star{i}`).TextColor3 == premium then 1 else 0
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
		t.expect(find(layer.ObbyTimer, "Star3").TextColor3 == kraft, "the dropped star is dim")
	end)

	t.test("the stage label names the climb, or the tower floor when the Sync says so", function()
		local api, layer = rig()
		api.render(hud())
		t.expect(find(layer.ObbyStage, "Name").Text == "Stage 4", "the stage line")
		api.render(hud({ stage = 12 }), "tower")
		t.expect(find(layer.ObbyStage, "Name").Text == "Tower floor 12", "the floor line")
	end)
end
