-- LevelBar (#1139): the bow-tail level bar under the Lune roblox fake. The clipped fill follows
-- progress, the bows light and pop as it reaches them (only then), the shine and flutter step
-- on the shared wind loop, gated motion settles both, and env.rbx carries what it reads.
local roblox = require("@lune/roblox")
local View = require("../templates/simulator/src/client/ui/LevelBar")
local LevelBar = require("../templates/simulator/src/shared/LevelBar")
local Theme = require("../templates/simulator/src/shared/Theme")
local PaperBow = require("../templates/simulator/src/client/ui/PaperBow")

-- A fake motion: springs land at once; pulse pops are counted per bow.
local function rig(live: boolean)
	local pops = {}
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
	}
	local o = { theme = Theme, rules = LevelBar, bow = PaperBow }
	return View.new({ rbx = roblox, motion = motion }, o), pops
end

return function(t)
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
		t.expect(bar.root:FindFirstChildOfClass("TextLabel") == nil, "no stray text on the bar")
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
end
