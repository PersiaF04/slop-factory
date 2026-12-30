-- CatchHud (#1756 S3, #1794) under the Lune roblox fake: render draws the Hud fields on
-- opaque paper chips, nil hides the strip, the chain row is hidden at chain 0, the multiplier
-- badge bumps when it steps up, stunned greys the badge, and the timer pulses only in the
-- last 5 s (gated motion never pulses).
local roblox = require("@lune/roblox")
local CatchHud = require("../templates/simulator/src/client/ui/CatchHud")
local Theme = require("../templates/simulator/src/shared/Theme")
local Slots = require("../templates/simulator/src/shared/Slots")

local function rig(live: boolean)
	local r = { pulses = {}, queues = 0 }
	local motion = {
		enabled = function()
			return live
		end,
		scale = function(node: any, kind: string)
			table.insert(r.pulses, `{node.Name}:{kind}`)
		end,
	}
	r.hud = CatchHud.mount({
		rbx = roblox,
		theme = Theme,
		motion = motion,
		delay = function(_: number, fn: () -> ())
			r.queues += 1
			fn()
		end,
		Fit = { apply = function() end },
		slot = Slots.mgCatch,
		layer = roblox.Instance.new("Frame"),
		fmt = function(n: number)
			return `fmt{n}`
		end,
		phone = true,
	})
	function r.find(name: string)
		return r.hud.root:FindFirstChild(name, true)
	end
	return r
end

local HUD = { score = 12480, caught = 34, chain = 12, mult = 2.5, left = 30, stunned = false }

return function(t)
	t.test("render draws score, caught, chain, multiplier and timer; nil hides", function()
		local r = rig(true)
		r.hud.render(HUD)
		t.expect(r.hud.root.Visible, "strip shows")
		t.expect(r.find("Score").Text == "fmt12480", `counted up, got {r.find("Score").Text}`)
		t.expect(r.find("Caught").Text == "★ 34", "caught count")
		t.expect(r.find("Chain").Text == "Chain 12", "chain line")
		t.expect(r.find("Mult").Text == "×2.5", "multiplier badge")
		t.expect(r.find("TimerText").Text == "0:30", "round timer")
		t.expect(r.find("ScoreChip").BackgroundTransparency == 0, "the kit chip is opaque")
		t.expect(r.find("ScoreChip").UIStroke ~= nil, "the kit chip carries its ink rim")
		t.expect(
			r.find("Timer").BackgroundColor3 == roblox.Color3.fromHex(Theme.base.skyDeep),
			"the timer is a coloured kit chip"
		)
		t.expect(
			r.find("TimerText").TextColor3 == roblox.Color3.fromHex(Theme.base.chalk),
			"chalk timer text"
		)
		t.expect(r.find("Score").TextColor3 ~= nil, "theme ink text")
		r.hud.render(nil)
		t.expect(not r.hud.root.Visible, "nil hides the strip")
	end)

	t.test("chain row is hidden at chain 0, not 'Chain 0'", function()
		local r = rig(true)
		r.hud.render({ score = 4, caught = 1, chain = 0, mult = 1, left = 40, stunned = false })
		t.expect(not r.find("Chain").Visible and not r.find("Mult").Visible, "no chain row")
	end)

	t.test("stunned shows the shard chip and greys the chain badge", function()
		local r = rig(true)
		r.hud.render({ score = 50, caught = 6, chain = 6, mult = 1.5, left = 20, stunned = true })
		t.expect(r.find("Stunned").Visible, "shard chip shows")
		t.expect(
			r.find("Stunned").BackgroundColor3 == roblox.Color3.fromHex(Theme.base.close),
			"the stun chip reads as danger"
		)
		t.expect(
			r.find("Mult").TextTransparency > 0 and r.find("Chain").TextTransparency > 0,
			"chain badge greyed"
		)
		r.hud.render({ score = 50, caught = 6, chain = 6, mult = 1.5, left = 20, stunned = false })
		t.expect(
			not r.find("Stunned").Visible and r.find("Mult").TextTransparency == 0,
			"stun clears"
		)
	end)

	t.test("the timer pulses only in the last 5 s, and never when motion is gated", function()
		local r = rig(true)
		r.hud.render({ score = 0, caught = 0, chain = 0, mult = 1, left = 30, stunned = false })
		t.expect(#r.pulses == 0, "no pulse at 30 s")
		r.hud.render({ score = 0, caught = 0, chain = 0, mult = 1, left = 4, stunned = false })
		t.expect(r.pulses[1] == "Timer:pulse", "pulses in the last 5 s")
		local g = rig(false)
		g.hud.render({ score = 0, caught = 0, chain = 0, mult = 1, left = 4, stunned = false })
		t.expect(#g.pulses == 0, "gated motion never pulses")
	end)

	t.test("longest lines draw whole: 'Chain 99' and '×4'", function()
		local r = rig(true)
		r.hud.render({ score = 9, caught = 99, chain = 99, mult = 4, left = 9, stunned = false })
		t.expect(r.find("Chain").Text == "Chain 99", "Chain 99 untruncated")
		t.expect(r.find("Mult").Text == "×4", "×4 untruncated")
		-- Layout-aware: each label has a real width and the three tile the
		-- chain row side by side (unsized labels pile up 0x0, as seen in
		-- Studio's TextFits=false overlap).
		local width = 0
		for _, name in { "Caught", "Chain", "Mult" } do
			local w = r.find(name).Size.X.Scale
			t.expect(w > 0, name .. " has a real width")
			width += w
		end
		t.expect(width <= 1.001, "chain labels tile the row without overlap")
		-- The timer chip is right-anchored; its span must stay inside the strip.
		local timer = r.find("Timer")
		t.expect(timer.Position.X.Scale <= 1, "timer right edge inside strip")
		t.expect(timer.Position.X.Scale - timer.Size.X.Scale >= 0, "timer left edge inside strip")
	end)
end
