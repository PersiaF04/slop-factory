-- The paper-craft prize wheel (#1182), built on fake instances: one label per wedge in a colour
-- that reads, a seam and a peg per edge, phone text never below 14, and no stray instances.
local Roulette = require("../templates/simulator/src/shared/Roulette")
local SpinWheel = require("../templates/simulator/src/client/ui/SpinWheel")
local Theme = require("../templates/simulator/src/shared/Theme")

local function fakes()
	local made = {}
	local value = table.pack
	local rbx = {
		Instance = {
			new = function(class: string)
				local inst = { ClassName = class, Rotation = 0 }
				table.insert(made, inst)
				return inst
			end,
		},
		UDim2 = { new = value, fromScale = value },
		UDim = { new = value },
		Vector2 = { new = value },
		Color3 = { fromHex = string.lower },
		Enum = { DominantAxis = { Height = "Height" }, FontWeight = { Heavy = 800 } },
		Font = { new = value },
		NumberSequence = { new = value },
		NumberSequenceKeypoint = { new = value },
	}
	return rbx, made
end

-- Deps on fakes: a hand-cranked clock and PreRender, a spawned rim loop run on demand.
local function deps(rbx: any, enabled: boolean)
	local d: any = { rbx = rbx, tokens = Theme.base, Theme = Theme, Roulette = Roulette }
	d.labels, d.phone, d.parent, d.now, d.sounds =
		{ "1", "2", "3", "4", "5", "6", "7", "8" }, true, {}, 0, {}
	d.motion = {
		enabled = function()
			return enabled
		end,
	}
	d.sfx = {
		play = function(cue)
			table.insert(d.sounds, { cue, d.now })
		end,
	}
	d.clock = function()
		return d.now
	end
	d.shown = function()
		return true
	end
	d.spawn = function(fn)
		d.rim = fn
	end
	d.onStep = function(fn)
		d.step = fn
		return function()
			d.step = nil
		end
	end
	return d
end

return function(t)
	t.test("a labelled, pegged wedge per prize that reads on its colour", function()
		local rbx, made = fakes()
		local labels = { "100", "200", "300", "500", "800", "1.2K", "2.5K", "6K" }
		local parent = {}
		local d = deps(rbx, true)
		d.parent, d.labels = parent, labels
		local wheel = SpinWheel.mount(d)
		t.expect(wheel.root.Parent == parent and wheel.root.Name == "Roulette", "mounted")
		local count, texts = {}, {}
		for _, inst in made do
			count[inst.ClassName] = (count[inst.ClassName] or 0) + if inst.Parent then 1 else 0
			if inst.ClassName == "TextLabel" then
				table.insert(texts, inst.Text)
				t.expect(inst.TextSize >= 14, "phone text >= 14")
				local wedge = Roulette.colours(Theme.base, #labels)[#texts]
				t.expect(Theme.contrast(inst.TextColor3, wedge) >= 4.5, `{inst.Text} reads`)
			end
		end
		t.expect(table.concat(texts, ",") == table.concat(labels, ","), "labels in wedge order")
		t.expect(count.UIGradient == #labels, "one painted half-disc per wedge")
		local fixed = 6 + 3 * #labels -- sheet, rim, face, 2 halves, paint, seams, pegs
		t.expect(count.Frame == fixed + Roulette.BULBS + 5, "plus bulbs, needle, shaft, tip, hub")
	end)

	t.test("spins out to the server's wedge, clicking slower, then lets go of PreRender", function()
		local rbx, made = fakes()
		local d = deps(rbx, true)
		local wheel, landed = SpinWheel.mount(d), 0
		wheel.spin(6, function()
			landed += 1
		end)
		t.expect(wheel.busy() and d.step, "spinning on PreRender")
		while d.step do
			d.now += 1 / 60
			d.step(1 / 60)
		end
		for _, inst in made do
			if inst.ZIndex == 30 then
				t.expect(Roulette.wedge(inst.Rotation, 8) == 6, "the needle rests on wedge 6")
			end
		end
		t.expect(landed == 1 and not wheel.busy(), "done once, then idle")
		local gaps = {}
		for i = 2, #d.sounds do
			gaps[i - 1] = d.sounds[i][2] - d.sounds[i - 1][2]
			t.expect(gaps[i - 1] >= Roulette.MIN_TICK - 1e-9, "clicks are throttled")
		end
		t.expect(#gaps > 10 and gaps[#gaps] > 4 * gaps[1], "the clicks slow down")
	end)

	t.test("reduced motion: lands at once, and the rim holds still", function()
		local rbx, made = fakes()
		local d = deps(rbx, false)
		local wheel, landed = SpinWheel.mount(d), false
		wheel.spin(2, function()
			landed = true
		end)
		t.expect(landed and not d.step and #d.sounds == 0, "no spin, no clicks")
		local beats = 0
		d.wait = function()
			beats += 1
			wheel.root.Parent = if beats > 3 then nil else d.parent
		end
		d.rim()
		local bulb = 0
		for _, inst in made do
			if inst.ZIndex == 5 then
				bulb += 1
				local on = inst.BackgroundColor3 == string.lower(Theme.base.premium)
				t.expect(
					on == Roulette.lit(bulb, 0, "still"),
					`bulb {bulb} holds the still pattern`
				)
			end
		end
		t.expect(beats == 4 and bulb == Roulette.BULBS, "the loop ends with the wheel")
	end)
end
