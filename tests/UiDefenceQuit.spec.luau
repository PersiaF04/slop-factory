-- The Defence run's Quit (playtest, 12-30): a chip while in a run, a confirm card, and
-- the DefenceQuit intent that ends the run on the server as a respawn does.
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Theme = require("../templates/simulator/src/shared/Theme")
local Defence = require("../templates/simulator/src/shared/Defence")
local Slots = require("../templates/simulator/src/shared/Slots")

return function(t)
	t.test("Quit asks first; Stay keeps the run, Quit sends the intent once", function()
		local layer, taps, quits = roblox.Instance.new("Frame"), {}, 0
		local ui = require("../templates/simulator/src/client/ui/DefenceQuit").mount({
			rbx = roblox,
			Theme = Theme,
			tokens = Theme.base,
			phone = true,
			Fit = { apply = function() end },
			slots = { button = Slots.defenceQuit, confirm = Slots.defenceQuitAsk },
			layer = layer,
			text = Defence.TEXT.quit,
			tap = function(button, fn)
				taps[button.Name] = fn -- Lune hands back a fresh userdata per lookup
			end,
			quit = function()
				quits += 1
			end,
		})
		local chip, ask =
			layer:FindFirstChild("DefenceQuit"), layer:FindFirstChild("DefenceQuitAsk")
		t.expect(ask:FindFirstChild("Stay") and ask:FindFirstChild("Quit"), "both answers")
		t.expect(not chip.Visible and not ask.Visible, "hidden outside a run")
		ui.render(true)
		t.expect(chip.Visible and chip.Text == Defence.TEXT.quit.button, "the chip in a run")
		taps.DefenceQuit()
		t.expect(ask.Visible and not chip.Visible and quits == 0, "a tap only asks")
		taps.Stay()
		t.expect(chip.Visible and not ask.Visible and quits == 0, "Stay keeps playing")
		taps.DefenceQuit()
		taps.Quit()
		t.expect(quits == 1 and not ask.Visible and not chip.Visible, "Quit sends once")
		ui.render(true)
		taps.DefenceQuit()
		ui.render(false)
		t.expect(not ask.Visible and not chip.Visible, "the run ending closes the card")
	end)

	t.test("the chip is 44 px+ in the top band, clear of the thumbstick and jump", function()
		for _, name in { "phone", "landscape", "tablet", "console" } do
			local s = Fit.SCREENS[name]
			local a = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
			local r = Fit.rect(Slots.defenceQuit, a)
			t.expect(r.width >= 44 and r.height >= 44, `{name}: {r.width}x{r.height}`)
			t.expect(r.y + r.height <= a.y + a.height * 0.3, `{name}: above the thumb zones`)
			for _, other in { "defenceWave", "defenceBanner", "defenceBoss", "defenceTutor" } do
				local o = Fit.rect(Slots[other], a)
				local w = math.min(r.x + r.width, o.x + o.width) - math.max(r.x, o.x)
				local h = math.min(r.y + r.height, o.y + o.height) - math.max(r.y, o.y)
				t.expect(not (w > 0 and h > 0), `{name}: Quit covers {other}`)
			end
		end
		t.expect(Slots.defenceQuit.tap and Slots.defenceQuit.defence, "a run-only tap slot")
	end)

	t.test("the server's DefenceQuit ends the run and walks the player to the hub", function()
		local src = fs.readFile("templates/simulator/src/server/DefenceServer.luau")
		local handler = src:match('"DefenceQuit", {}, function%(player, _%)(.-)\n\tend%)')
		t.expect(handler ~= nil, "the DefenceQuit remote")
		t.expect((handler :: string):find("endRun(player)", 1, true) ~= nil, "ends the run")
		t.expect((handler :: string):find("PivotTo(spawn.CFrame", 1, true) ~= nil, "to the hub")
	end)
end
