-- LevelBar (#1139): the bow-tail level bar under the Lune roblox fake. The clipped fill follows
-- progress, the bows light and pop as it reaches them (only then), the shine and flutter step
-- on the shared wind loop, gated motion settles both, and env.rbx carries what it reads. A
-- level-up flashes, stamps and throws pooled flecks that all go back; a newer one retargets.
local roblox = require("@lune/roblox")
local View = require("../templates/simulator/src/client/ui/LevelBar")
local Shipped = require("../templates/simulator/src/shared/LevelBar")
-- Kite Rush ships the bar with no bows (Persia, 12-26: clutter); the bow tail is still the
-- component's feature, so these tests drive it with eight.
local LevelBar = setmetatable({ BOWS = 8 }, { __index = Shipped }) :: any
local Theme = require("../templates/simulator/src/shared/Theme")
local PaperBow = require("../templates/simulator/src/client/ui/PaperBow")

-- A fake motion: tweens and springs land at once; pulse pops are counted per bow. Delays
-- queue until run(); the pool counts what is out.
local function rig(live: boolean, rules: any?)
	local pops, queue, out = {}, {}, {}
	local motion = {
		enabled = function()
			return live
		end,
		scale = function(gui: any, name: string)
			pops[gui.Name] = (pops[gui.Name] or 0) + (if name == "pulse" then 1 else 100)
		end,
		spring = function(_, onValue: (number) -> ())
			return { set = onValue, snap = onValue }
		end,
		tween = function(inst: any, _: string, goal: any)
			for k, v in goal do
				inst[k] = v
			end
		end,
		scaleOf = function(gui: any)
			local s = gui:FindFirstChild("MotionScale") or roblox.Instance.new("UIScale")
			s.Name, s.Parent = "MotionScale", gui
			return s
		end,
	}
	local fx = {
		lease = function()
			local piece = roblox.Instance.new("ImageLabel")
			out[piece] = true
			return piece
		end,
		release = function(piece: any)
			piece.Parent, out[piece] = nil, nil
		end,
	}
	local function run() -- every queued delay, and the delays those queue
		while #queue > 0 do
			table.remove(queue, 1)()
		end
	end
	local delay = function(_, fn: () -> ())
		table.insert(queue, fn)
	end
	local o = { theme = Theme, rules = rules or LevelBar, bow = PaperBow, phone = true }
	return View.new({ rbx = roblox, motion = motion, fx = fx, delay = delay }, o), pops, run, out
end

return function(t)
	t.test("Kite Rush's level bar draws no bows", function()
		t.expect(Shipped.BOWS == 0, "no bows on the shipped bar")
		local bar = rig(true, Shipped)
		t.expect(bar.root:FindFirstChild("Bow1") == nil, "none built")
		bar.set(1) -- a full bar with no bows to light
		t.expect(bar.root.String.Clip.Size.X.Scale == 1, "the fill still runs")
	end)

	t.test("the client's env.rbx carries every global LevelBar reads", function()
		local fs = require("@lune/fs")
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local block = client:match("\nlocal env = {\n\trbx = (%b{})")
		t.expect(block ~= nil, "found the client's env.rbx table")
		local view = fs.readFile("templates/simulator/src/client/ui/LevelBar.luau")
		for name in view:gmatch("rbx%.(%w+)") do
			t.expect(block:find(`\n%s*{name} = `) ~= nil, `env.rbx is missing {name}`)
		end
	end)

	t.test("a clipped fill sized to progress, spanning the string; a shine; eight bows", function()
		local bar = rig(true)
		local clip = bar.root.String.Clip
		t.expect(clip.ClipsDescendants and clip.Size.X.Scale == 0, "starts empty")
		bar.set(0.5)
		t.expect(clip.Size.X.Scale == 0.5 and clip.Fill.Size.X.Scale == 2, "fill spans the string")
		t.expect(clip.Shine:FindFirstChildOfClass("UIGradient") ~= nil)
		t.expect(bar.root:FindFirstChild(`Bow{LevelBar.BOWS}`) ~= nil)
		t.expect(not bar.root.Stamp.Visible, "the stamp waits hidden")
	end)

	t.test("bows light and pop once as the fill reaches them; a drop just empties them", function()
		local bar, pops = rig(true)
		local lit = function(i: number)
			return bar.root[`Bow{i}`].WingL.BackgroundColor3
				~= roblox.Color3.fromHex(Theme.base.paper)
		end
		bar.set(0.5)
		t.expect(pops.Bow4 == 1 and pops.Bow5 == nil and lit(4) and not lit(5), "bows 1-4 pop")
		bar.set(0.55)
		t.expect(pops.Bow4 == 1, "no second pop between bows")
		bar.set(1)
		t.expect(pops.Bow8 == 1 and lit(8), "the goal bow pops on a full bar")
		bar.set(0.04)
		t.expect(pops.Bow1 == 1 and not lit(1), "a drop never pops")
	end)

	t.test("the wind loop flutters bows and moves the shine; gated, set settles them", function()
		local bar, mid = rig(true), LevelBar.SHIMMER.sweep / 2
		bar.step(mid, 1)
		local band = bar.root.String.Clip.Shine:FindFirstChildOfClass("UIGradient")
		t.expect(math.abs(band.Offset.X) < 1e-6, "the band is mid-bar")
		local want = LevelBar.flutter(2, mid, 1)
		t.expect(math.abs(bar.root.Bow2.Rotation - want) < 1e-4, "Rotation is a float32")
		local still = rig(false)
		still.step(0.3, 1) -- the shared loop's last frame before Reduced Motion came on
		still.set(0.3)
		local g = still.root.String.Clip.Shine:FindFirstChildOfClass("UIGradient")
		t.expect(still.root.Bow2.Rotation == 0 and g.Offset.X == -1, "straight, band off the bar")
	end)
	t.test("a level-up flashes, stamps LEVEL N!, throws flecks and refills the bows", function()
		local bar, pops, run, out = rig(true)
		bar.set(1)
		bar.levelled(12)
		local stamp = bar.root.Stamp
		t.expect(stamp.Visible and stamp.Text == "LEVEL 12!" and stamp.TextSize >= 14)
		t.expect(bar.root.String.Clip.Size.X.Scale == 0, "the bar empties for the new level")
		local n = 0
		for _ in out do
			n += 1
		end
		t.expect(n == LevelBar.CONFETTI, `{n} flecks`)
		bar.set(0.25) -- the same frame's balance change: the price was paid
		run()
		t.expect(bar.root.String.Clip.Size.X.Scale == 0.25 and pops.Bow2 == 2, "refills, pops")
		t.expect(not stamp.Visible and next(out) == nil, "stamp gone, every fleck back")
	end)

	t.test("a newer level-up retargets; gated, the stamp shows still with no flecks", function()
		local bar, _, run, out = rig(true)
		bar.levelled(3)
		bar.levelled(4)
		run()
		t.expect(bar.root.Stamp.Text == "LEVEL 4!" and next(out) == nil)
		local still, _, runStill, none = rig(false)
		still.levelled(5)
		t.expect(still.root.Stamp.Visible and next(none) == nil, "no flecks, still readable")
		t.expect(still.root.String.Flash.BackgroundTransparency == 1, "no flash")
		t.expect(still.root.Stamp.MotionScale.Scale == 1, "no slam")
		runStill()
		t.expect(not still.root.Stamp.Visible)
	end)
end
