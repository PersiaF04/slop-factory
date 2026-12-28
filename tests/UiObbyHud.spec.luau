local Theme = require("../templates/simulator/src/shared/Theme")
local Slots = require("../templates/simulator/src/shared/Slots")
local ObbyStage = require("../templates/simulator/src/shared/ObbyStage")
local ObbyHud = require("../templates/simulator/src/client/ui/ObbyHud")
local roblox = require("@lune/roblox") :: any

local function mount()
	local popped, wobbled = {}, {}
	local api = ObbyHud.mount({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		slots = Slots,
		ObbyStage = ObbyStage,
		fit = function(node, sl)
			node.Size = roblox.UDim2.fromScale(sl.size[1], sl.size[2])
			node.Position = roblox.UDim2.new(sl.pos[1], 0, sl.pos[2], 0)
			node.AnchorPoint = roblox.Vector2.new(sl.anchor[1], sl.anchor[2])
		end,
		motion = {
			scale = function(g, name)
				popped[g.Name] = name
			end,
			spring = function(init, fn)
				wobbled[#wobbled + 1] = init
				fn(0)
			end,
		},
		layer = roblox.Instance.new("Frame"),
	})
	return { api = api, popped = popped, wobbled = wobbled }
end
local function hud(o)
	local b = { stage = 4, checkpoint = 0, of = 10, time = 0, deaths = 0, par = 90 }
	for k, v in o do
		b[k] = v
	end
	return b
end

return function(t)
	t.test("nil hides; render fills the stage label and the timer format", function()
		local m = mount()
		m.api.render(nil)
		t.expect(not m.api.root.Visible, "nil hides")
		m.api.render(hud({}))
		t.expect(m.api.root.Visible, "render shows")
		t.expect(m.api.root.Timer.Stage.Text == "Stage 4", "stage label")
		m.api.render({
			stage = 12,
			checkpoint = 0,
			of = 10,
			time = 83.4,
			deaths = 0,
			par = 90,
			tower = true,
		})
		local v = m.api.root
		t.expect(v.Timer.Stage.Text == "Tower floor 12", "tower label")
		t.expect(v.Timer.Time.Text == "1:23.4", "m:ss.t")
		t.expect(v.Timer.Par.Text == "par 1:30", "the par marker")
	end)
	t.test("pips light to the checkpoint and pop only on the rising edge", function()
		local m = mount()
		m.api.render(hud({ stage = 1, checkpoint = 3, of = 10, time = 10, deaths = 0, par = 90 }))
		local chip = m.api.root.Pips
		t.expect(
			chip.Pip3.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.accent)
				and chip.Pip4.BackgroundColor3 ~= roblox.Color3.fromHex(Theme.base.accent),
			"first three lit"
		)
		t.expect(m.popped.Pip1 == "pulse", "new flags pop")
		m.api.render(hud({ stage = 1, checkpoint = 3, of = 10, time = 12, deaths = 0, par = 90 }))
		t.expect(m.popped.Pip4 == nil, "no re-pop on the same render")
	end)
	t.test("the timer warns past par and stars preview the run's pace", function()
		local m = mount()
		m.api.render(hud({ time = 100, par = 90 }))
		local v = m.api.root
		t.expect(v.Timer.Time.TextColor3 == roblox.Color3.fromHex(ObbyHud.WARM), "over par = warm")
		t.expect(v.Falls.Stars.Text == "★★☆", "past par, no falls: on track for 2")
		m.api.render(hud({ time = 50 }))
		t.expect(
			v.Timer.Time.TextColor3 == roblox.Color3.fromHex(Theme.base.ink)
				and v.Falls.Stars.Text == "★★★",
			"under par: ink and 3 stars"
		)
	end)
	t.test("Falls counts the deaths and wobbles once per new fall", function()
		local m = mount()
		m.api.render(hud({ time = 10, deaths = 1 }))
		m.api.render(hud({ time = 12, deaths = 2 }))
		t.expect(m.api.root.Falls.Text.Text == "Falls 2", "the falls chip")
		t.expect(#m.wobbled == 2, "one wobble per new fall")
		m.api.render(hud({ time = 14, deaths = 2 }))
		t.expect(#m.wobbled == 2, "no wobble without a new fall")
	end)
end
