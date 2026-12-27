-- FxPool (#1132): pooled effects with the low-end phone budget enforced in one place, and
-- no bursts under reduced motion or Effects: Lite.
local FxPool = require("../templates/simulator/src/client/ui/FxPool")

local function rig(enabled: boolean)
	local made = 0
	local fx = FxPool.new({
		Instance = {
			new = function(class: string)
				made += 1
				return { ClassName = class, Parent = "somewhere", Adornee = "chest" }
			end,
		},
		motion = {
			enabled = function()
				return enabled
			end,
		},
	})
	return fx, function()
		return made
	end
end

return function(t)
	t.test("the #1131 budget: 8 coins, 8 particles, 1 viewport, 5 highlights, 2 groups", function()
		local b = FxPool.BUDGET
		t.expect(b.coins == 8 and b.particles == 8 and b.viewport == 1, "bursts and viewport")
		t.expect(b.highlight == 5 and b.canvasGroup == 2, "highlights and canvas groups")
	end)

	t.test("leases stop at the budget and released instances are reused", function()
		local fx, made = rig(true)
		for kind, cap in { viewport = 1, highlight = 5, canvasGroup = 2 } do
			local got = {}
			for _ = 1, cap do
				table.insert(got, fx.lease(kind :: any))
			end
			t.expect(#got == cap and fx.lease(kind :: any) == nil, `{kind} capped at {cap}`)
			t.expect(fx.live(kind :: any) == cap, kind)
			fx.release(got[1])
			t.expect(got[1].Parent == nil and fx.live(kind :: any) == cap - 1, "released")
			t.expect(fx.lease(kind :: any) == got[1], `{kind} reused`)
		end
		t.expect(made() == 8, "no instance made twice")
		local hl = fx.lease("highlight")
		t.expect(hl == nil, "still full")
		fx.release({}) -- not ours: ignored
		t.expect(fx.live("highlight") == 5, "unknown releases ignored")
		t.expect(not pcall(fx.lease, "sparkle" :: any), "unknown kinds fail loudly")
	end)

	t.test("a burst emits at most 8 particles, and none when gated", function()
		local emitted = {}
		local emitter = {
			Emit = function(_, n)
				table.insert(emitted, n)
			end,
		}
		local fx = rig(true)
		t.expect(fx.particles(emitter, 30) == 8 and fx.particles(emitter, 3) == 3, "capped")
		t.expect(fx.particles(emitter, 0) == 0 and #emitted == 2, "an empty burst emits nothing")
		local lite = rig(false)
		t.expect(lite.particles(emitter, 5) == 0 and #emitted == 2, "Lite and reduced motion")
	end)
end
