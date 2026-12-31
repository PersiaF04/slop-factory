-- FxPool (#1132): pooled effects with the low-end phone budget enforced in one place, and
-- no bursts under reduced motion or Effects: Lite.
local FxPool = require("../templates/simulator/src/client/ui/FxPool")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox")

local function rig(enabled: boolean, lite: boolean?)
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
			lite = function()
				return lite == true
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
		t.expect(b.coins == 8 and b.particles == 8 and b.viewport == 1, "bursts and preview")
		t.expect(
			b.highlight == 5 and b.canvasGroup == 2 and b.critterViewport == 20,
			"highlights, groups and portraits"
		)
	end)

	t.test("leases stop at the budget and released instances are reused", function()
		local fx, made = rig(true)
		for kind, cap in { viewport = 1, critterViewport = 20, highlight = 5, canvasGroup = 2 } do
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
		t.expect(made() == 28, "no instance made twice")
		local hl = fx.lease("highlight")
		t.expect(hl == nil, "still full")
		fx.release({}) -- not ours: ignored
		t.expect(fx.live("highlight") == 5, "unknown releases ignored")
		t.expect(not pcall(fx.lease, "sparkle" :: any), "unknown kinds fail loudly")
	end)

	t.test("Lite withholds highlights; reduced motion alone keeps them (#1569)", function()
		local lite = rig(false, true)
		t.expect(lite.lease("highlight") == nil, "Lite reads as the capped case")
		local calm = rig(false, false)
		t.expect(calm.lease("highlight") ~= nil, "reduced motion keeps the outline")
		local full = rig(true, false)
		t.expect(full.lease("viewport") ~= nil, "only highlights gate on Lite")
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
		-- #1569: a lower graphics level's budget scales the burst, never to nothing.
		local half = FxPool.new({
			Instance = {},
			motion = {
				enabled = function()
					return true
				end,
				lite = function()
					return false
				end,
			},
			budget = function()
				return { rate = 0.5 }
			end,
		})
		t.expect(half.particles(emitter, 30) == 4 and half.particles(emitter, 3) == 2, "halved")
		t.expect(half.particles(emitter, 1) == 1 and half.particles(emitter, 0) == 0, "floor of 1")
	end)

	t.test("coins scatter then arc to the counter, release, and call done once", function()
		local tweens, gated, all, waits = {}, false, {}, {}
		local function inst(class: string): any
			local n: any = { ClassName = class }
			n.Changed = { -- a NumberValue's signal: the arc's clock
				Connect = function(_, fn)
					n.listener = fn
					return {
						Disconnect = function()
							n.listener = nil
						end,
					}
				end,
			}
			function n.FindFirstChild(self, name: string)
				for _, k in all do
					if k.Parent == self and k.Name == name then
						return k
					end
				end
				return nil
			end
			table.insert(all, n)
			return n
		end
		local layer = { AbsolutePosition = roblox.Vector2.new(10, 20) }
		local fx = FxPool.new({
			Instance = { new = inst },
			rbx = roblox,
			theme = Theme,
			billboards = "PlayerGui",
			layer = function()
				return layer
			end,
			delay = function(seconds, fn)
				table.insert(waits, seconds)
				fn()
			end,
			motion = {
				enabled = function()
					return not gated
				end,
				tween = function(i, name, goal)
					local tw = { i = i, name = name, goal = goal, Completed = {} }
					function tw.Completed.Once(_, fn)
						tw.done = fn
					end
					table.insert(tweens, tw)
					return tw
				end,
			},
		})
		local done = 0
		local function bump()
			done += 1
		end
		local from, to = roblox.Vector2.new(110, 220), roblox.Vector2.new(510, 20)
		t.expect(fx.coins(from, to, { count = 20, image = "rbxassetid://1", done = bump }) == 8)
		t.expect(#tweens == 8 and tweens[1].name == "scatter" and fx.live("image") == 8, "out")
		for i = 1, 8 do
			tweens[i].done()
		end
		t.expect(waits[2] == 0.03 and math.abs(waits[8] - 0.21) < 1e-9, "30 ms apart by default")
		local coin, clock = tweens[1].i, tweens[9].i
		t.expect(tweens[9].name == "fly" and clock.ClassName == "NumberValue", "an arc clock")
		t.expect(tweens[9].goal.Value == 1 and fx.live("value") == 8, "one clock a coin")
		local out = tweens[1].goal.Position -- where the scatter sends it
		clock.listener(0)
		t.expect(coin.Position == out, "the arc starts where the scatter ended")
		clock.listener(0.5)
		local mid, line = coin.Position, (out.X.Offset + 500) / 2
		t.expect(math.abs(mid.X.Offset - line) > 20, "mid-flight it bows off the straight line")
		for i = 9, 16 do
			t.expect(done == 0, "done waits for the last coin")
			tweens[i].done()
		end
		t.expect(coin.Position == roblox.UDim2.fromOffset(500, 0), "it lands on the counter")
		t.expect(clock.listener == nil and fx.live("value") == 0, "clocks disconnect and pool")
		t.expect(done == 1 and fx.live("image") == 0, "all landed and pooled")
		local bb = fx.pop("Part", "+12")
		local label = bb:FindFirstChild("Label")
		t.expect(bb.Adornee == "Part" and bb.Parent == "PlayerGui" and label.Text == "+12", "pop")
		t.expect(label.TextSize == Theme.size("number") and tweens[17].name == "rise", "rises")
		tweens[18].done()
		t.expect(fx.live("pop") == 0 and fx.pop("Part", "+5") == bb, "pooled and reused")
		t.expect(#all == 8 + 8 + 3, "the label and stroke are built once")
		fx.coins(from, to, { count = 4, image = "x", gap = 0.05 })
		t.expect(
			math.abs(waits[#waits] - 0.15) < 1e-9 and #all == 8 + 8 + 3,
			"a gap; pooled coins and clocks"
		)
		gated = true
		t.expect(fx.coins(from, to, { count = 5, image = "x", done = bump }) == 0 and done == 2)
		t.expect(fx.pop("Part", "+3") == nil, "no pops when gated")
	end)

	t.test("disc coins are paper diamonds with an ink edge, and pooled coins forget it", function()
		local made: { any } = {}
		local fx = FxPool.new({
			Instance = {
				new = function(class: string)
					local n: any = { ClassName = class }
					function n.FindFirstChild(self, name: string)
						for _, k in made do
							if k.Parent == self and k.Name == name then
								return k
							end
						end
						return nil
					end
					table.insert(made, n)
					return n
				end,
			},
			rbx = roblox,
			theme = Theme,
			layer = function()
				return { AbsolutePosition = roblox.Vector2.new(0, 0) }
			end,
			delay = function() end, -- the flight never starts: coins stay leased
			motion = {
				enabled = function()
					return true
				end,
			},
		})
		local at = roblox.Vector2.new(0, 0)
		fx.coins(at, at, { count = 1, disc = Theme.base.premium })
		local coin, edge = made[1], made[2]
		t.expect(coin.Image == "" and coin.BackgroundTransparency == 0, "no image, a filled chip")
		t.expect(coin.Rotation == 45 and edge.Name == "Edge" and edge.Enabled, "an inked diamond")
		t.expect(coin.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.premium), "its colour")
		fx.release(coin)
		fx.coins(at, at, { count = 1, image = "rbxassetid://1" })
		t.expect(made[1].Rotation == 0 and not edge.Enabled and #made == 2, "an image coin again")
	end)
end
