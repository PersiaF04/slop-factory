-- EventDress (#1145): the HUD's event wardrobe paints what is added at once, cross-fades it on
-- Motion's grade when an event's tokens are worn, ignores the same look, and forgets
-- destroyed elements.
local Dress = require("../templates/simulator/src/client/ui/EventDress")
local EventLook = require("../templates/simulator/src/shared/EventLook")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local tweens = {}
	local motion = {
		tween = function(inst: any, name: string, goal: any)
			table.insert(tweens, name)
			for k, v in goal do
				inst[k] = v
			end
		end,
	}
	local hex = {
		fromHex = function(h: string)
			return h
		end,
	}
	return Dress.mount({ motion = motion, Color3 = hex, theme = Theme }), tweens
end

-- A fake element: a Destroying signal the spec fires by hand.
local function element()
	local e = { fns = {} }
	e.Destroying = {
		Once = function(_, fn: () -> ())
			table.insert(e.fns, fn)
		end,
	}
	return e
end

local EVENT = EventLook.tokens({ event = {} })

return function(t)
	t.test("an added element takes the worn tokens' role at once", function()
		local dress = rig()
		local band, text, tail = element(), element(), element()
		dress.add(band, "BackgroundColor3", "accent")
		dress.add(text, "TextColor3", "onAccent")
		dress.add(tail, "BackgroundColor3", "kraft")
		t.expect(
			band.BackgroundColor3 == Theme.base.accent and tail.BackgroundColor3 == Theme.base.kraft
		)
		t.expect(text.TextColor3 == Theme.textOn(Theme.base, "accent"), "text that reads on it")
	end)

	t.test("wearing an event cross-fades every element on the grade, once", function()
		local dress, tweens = rig()
		local band, text = element(), element()
		dress.add(band, "BackgroundColor3", "accent")
		dress.add(band, "BorderColor3", "kraft") -- two props, one tween
		dress.add(text, "TextColor3", "onAccent")
		dress.wear(EVENT)
		t.expect(band.BackgroundColor3 == EVENT.accent and band.BorderColor3 == EVENT.kraft)
		t.expect(text.TextColor3 == Theme.textOn(EVENT, "accent") and dress.tokens() == EVENT)
		t.expect(#tweens == 2 and tweens[1] == "grade", `{#tweens} tweens`)
		dress.wear(EVENT)
		t.expect(#tweens == 2, "the same look is a no-op")
		dress.wear(Theme.base)
		t.expect(band.BackgroundColor3 == Theme.base.accent, "back to the base after it ends")
	end)

	t.test("a destroyed element drops out", function()
		local dress, tweens = rig()
		local band = element()
		dress.add(band, "BackgroundColor3", "accent")
		band.fns[1]()
		dress.wear(EVENT)
		t.expect(#tweens == 0 and band.BackgroundColor3 == Theme.base.accent, "left alone")
	end)

	t.test("a colour its owner has since changed is left to the owner", function()
		local dress, tweens = rig()
		local fill, band = element(), element()
		dress.add(fill, "BackgroundColor3", "accent")
		dress.add(band, "BackgroundColor3", "accent")
		t.expect(dress.has(fill) and dress.has(band), "both dressed")
		fill.BackgroundColor3 = Theme.base.buy -- the quest finished: its fill turns green
		dress.wear(EVENT)
		t.expect(fill.BackgroundColor3 == Theme.base.buy and not dress.has(fill), "left alone")
		t.expect(band.BackgroundColor3 == EVENT.accent and #tweens == 1, "the rest still wear it")
	end)
end
