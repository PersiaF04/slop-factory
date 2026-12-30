-- UiObbyToast (#1756): the Sync's checkpoint pops the "Stage k/of" chip once each and it
-- tucks itself away; `ended = "fell"` inks the Transition layer until respawn() lifts it —
-- a hard cut under Lite / reduced motion — and the toast slot fits every screen.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox") :: any
local Theme = require("../templates/simulator/src/shared/Theme")
local Session = require("../templates/simulator/src/shared/MinigameSession")
local Slots = require("../templates/simulator/src/shared/Slots")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local ObbyToast = require("../templates/simulator/src/client/ui/ObbyToast")

local function motion(on: boolean)
	local m = { tweens = {} :: { any } }
	function m.enabled()
		return on
	end
	function m.tween(inst: any, _: string, goal: any)
		table.insert(m.tweens, goal)
		for k, v in goal do
			inst[k] = v -- the fake lands the goal at once, like a finished tween
		end
		return nil
	end
	function m.scale() end
	return m
end

local function rig(on: boolean)
	local layer, cover, timers, m =
		roblox.Instance.new("Frame"), roblox.Instance.new("Frame"), {}, motion(on)
	local api = ObbyToast.mount({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		motion = m,
		phone = true,
		Fit = { apply = function() end },
		slot = Slots.obbyToast,
		layer = layer,
		cover = cover,
		text = Session.TEXT,
		delay = function(_, fn)
			table.insert(timers, fn)
		end,
	})
	return api, layer:FindFirstChild("ObbyToast"), cover:FindFirstChild("ObbyInk"), timers, m
end

local function hud(over: any?)
	local base = { stage = 2, checkpoint = 1, of = 21, time = 0, deaths = 0, par = 147 }
	for k, v in over or {} do
		base[k] = v
	end
	return { hud = base }
end

return function(t)
	t.test("each new checkpoint pops the counter chip once; its own clock tucks it away", function()
		local api, chip, _, timers = rig(true)
		api.render(hud())
		t.expect(chip.Visible and chip.Text.Text == "Stage 1/21", chip.Text.Text)
		t.expect(#timers == 1, "one hide queued")
		api.render(hud()) -- the same checkpoint again (the per-second clock push)
		t.expect(#timers == 1, "no re-pop on the same checkpoint")
		api.render(hud({ checkpoint = 4 }))
		t.expect(chip.Text.Text == "Stage 4/21" and #timers == 2, "the next checkpoint pops")
		timers[2]()
		t.expect(not chip.Visible, "the chip tucks itself away")
		api.render({ ended = "chest" }) -- the run's over: hud nil clears the count
		api.render(hud())
		t.expect(chip.Visible and chip.Text.Text == "Stage 1/21", "a new run re-toasts")
	end)

	t.test("a fall inks the screen until the respawn; other endings don't", function()
		local api, _, ink, _, m = rig(true)
		api.render({ ended = "chest" })
		t.expect(not ink.Visible, "a finish never inks")
		api.render({ ended = "fell" })
		t.expect(ink.Visible and ink.BackgroundTransparency == 0, "the fall covered")
		t.expect(#m.tweens == 1 and m.tweens[1].BackgroundTransparency == 0, "it faded in")
		api.respawn()
		t.expect(not ink.Visible, "the respawn lifted it")
		api.render(hud({ deaths = 1 }))
		t.expect(ink.Visible, "a mid-run death count covers too")
	end)

	t.test("Lite / reduced motion hard-cuts the cover, never tweens it", function()
		local api, _, ink, _, m = rig(false)
		api.render({ ended = "fell" })
		t.expect(ink.Visible and ink.BackgroundTransparency == 0, "cut to ink")
		t.expect(#m.tweens == 0, "no fade tween")
		api.respawn()
		t.expect(not ink.Visible and #m.tweens == 0, "the lift is instant too")
	end)

	t.test("the toast slot holds its line inside the safe area; ObbyView mounts it", function()
		local s = Fit.SCREENS.landscape -- the phone the obby mostly plays on
		local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
		local r = Fit.rect(Slots.obbyToast, area)
		t.expect(
			r.x >= area.x
				and r.x + r.width <= area.x + area.width
				and r.y >= area.y
				and r.y + r.height <= area.y + area.height,
			"inside the safe area"
		)
		t.expect(#Fit.check({ toast = Slots.obbyToast }, "landscape") == 0, "its line fits")
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(init:find("require(script.ObbyView).mount(env, remotes)", 1, true), "mounted")
	end)
end
