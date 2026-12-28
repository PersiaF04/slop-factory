-- The Patchwork raid's phase bar (#1189, #1756 A3) under the Lune roblox fake, motion gated.
local roblox = require("@lune/roblox")
local Hud = require("../templates/simulator/src/shared/RaidHud")
local Theme = require("../templates/simulator/src/shared/Theme")
local hex = roblox.Color3.fromHex

local function mount(angle: (() -> number)?)
	local motion = require("../templates/simulator/src/client/ui/Motion").new({
		TweenInfo = { new = function() end },
		Enum = roblox.Enum,
		Instance = roblox.Instance,
		Spring = require("../packages/framework/src/Spring"),
		reducedMotion = function()
			return true
		end,
	} :: any)
	local d: any = { rbx = roblox, Theme = Theme, tokens = Theme.base, Hud = Hud, motion = motion }
	d.Fit, d.slot, d.layer, d.phone =
		{ apply = function() end }, {}, roblox.Instance.new("Frame"), true
	d.phases = require("../templates/simulator/src/shared/RaidPhases")
	d.angle = angle
	return require("../templates/simulator/src/client/ui/RaidBar").mount(d), d.layer.RaidBar, d
end

local function text(root: any, words: string): any?
	for _, g in root:GetDescendants() do
		if g:IsA("TextLabel") and g.Text == words then
			return g
		end
	end
	return nil
end

return function(t)
	t.test("health, phase tint, seams, clock, a rebuild-free sync, 14 pt text", function()
		local bar, root = mount()
		local by = {}
		bar.set({ phase = "on", left = 90, shields = 3, total = 6 })
		local count = #root:GetDescendants()
		bar.set({ phase = "on", left = 90, shields = 3, total = 6 })
		t.expect(#root:GetDescendants() == count and root.Visible, "shown; a sync builds nothing")
		for _, g in root:GetDescendants() do
			if g:IsA("GuiObject") then
				by[g.ZIndex] = (by[g.ZIndex] or 0) + 1
				by[g.ZIndex .. (if g:IsA("TextLabel") then g.Text else "")] = g
				t.expect(not g:IsA("TextLabel") or g.TextSize >= 14 and not g.TextScaled)
			end
		end
		t.expect(math.abs(by["3"].Size.X.Scale - 0.5) < 1e-6, "half the shields up")
		t.expect(by["3"].BackgroundColor3 == hex(Theme.base.accent), "phase 2")
		t.expect(by[4] == Hud.PHASES - 1 and by["63/6"] and by["5"].BackgroundTransparency == 1)
		local clock = by["11:30"]
		bar.clock(12)
		t.expect(clock.Text == "0:12" and clock.Parent.BackgroundColor3 == hex(Theme.base.close))
		bar.set({ phase = "on", left = 50, shields = 0, total = 6, result = "won" })
		t.expect(not root.Visible and bar.party.Parent, "hidden with a result; the party strip")
	end)

	t.test("the steps light in order and the progress row follows the phase", function()
		local bar, root = mount()
		local function step(i: number)
			return root:FindFirstChild(`Step{i}`, true)
		end
		bar.set({ phase = "on", left = 90, shields = 4, total = 11, step = "shields" })
		t.expect(step(1).BackgroundColor3 == hex(Theme.base.paper), "the running step lit")
		t.expect(
			step(1):FindFirstChildOfClass("UIStroke").Transparency == 0
				and not step(1).Tick1.Visible,
			"lit but not ticked"
		)
		t.expect(
			math.abs(step(3):FindFirstChildOfClass("TextLabel").TextTransparency - 0.45) < 0.01,
			"the last step dim"
		)
		bar.set({
			phase = "on",
			left = 80,
			total = 11,
			step = "gears",
			players = 4,
			gears = { loaded = { 2, 1, 0 }, carrying = true },
		})
		local gears = root:FindFirstChild("Gears", true)
		local carry = root:FindFirstChild("Carry", true)
		t.expect(
			step(1).BackgroundColor3 == hex(Theme.base.accent)
				and step(1).Tick1.Visible
				and step(1).Tick2.Visible
				and not step(1):FindFirstChildOfClass("TextLabel").Visible,
			"shields done: the tick takes the word's place"
		)
		t.expect(step(2).BackgroundColor3 == hex(Theme.base.paper), "gears lit")
		t.expect(
			gears.Visible and not root:FindFirstChild("Track", true).Visible,
			"the gauges over the track"
		)
		local g2 = gears.Gauge2
		t.expect(
			g2:FindFirstChildOfClass("TextLabel").Text == "1/3"
				and gears.Gauge3:FindFirstChildOfClass("TextLabel").Text == "0/3",
			"each cannon's cores"
		)
		t.expect(
			g2:FindFirstChildOfClass("TextLabel").TextColor3
				== hex(Theme.textOn(Theme.base, "paper")),
			"the count is ink on paper, not on the fill"
		)
		t.expect(
			g2.Track:FindFirstChildOfClass("UIPadding").PaddingLeft.Offset == 2
				and g2.Track:FindFirstChildOfClass("Frame").Position.X.Offset == 0,
			"the fill sits 2 px inside its ink track"
		)
		local words = {}
		for _, g in carry:GetDescendants() do
			if g:IsA("TextLabel") then
				words[g.Text] = true
			end
		end
		t.expect(
			carry.Visible and words[Hud.TEXT.carry] and words[Hud.TEXT.slow],
			"the carry banner says both lines"
		)
		t.expect(not bar.party.Visible, "the party strip steps aside")
		bar.set({
			phase = "on",
			left = 40,
			total = 11,
			step = "core",
			players = 4,
			core = { hp = 40, max = 60 },
		})
		local track = root:FindFirstChild("Track", true)
		t.expect(
			track.Visible and not gears.Visible and not carry.Visible and not bar.party.Visible,
			"the track is back; the party strip lends its zone to the dive chip"
		)
		t.expect(text(root, "Core 40/60") ~= nil, "the core's HP in the track")
		local prompt = root:FindFirstChild("Prompt", true)
		t.expect(
			prompt and prompt.Visible and prompt.BackgroundColor3 == hex(Theme.base.accent),
			"the dive prompt is an accent chip at the card's foot"
		)
		local dive = text(root, Hud.TEXT.dive)
		t.expect(
			dive ~= nil and dive.TextColor3 == hex(Theme.textOn(Theme.base, "accent")),
			"ink on accent, never accent on paper"
		)
		for _, g in track:GetChildren() do
			if g:IsA("GuiObject") and g.ZIndex == 4 then
				t.expect(not g.Visible, "the seams belong to the shields")
			end
		end
	end)

	t.test("the edge arc warns only in the sweep's last second, on the beam's side", function()
		local a = 40
		local bar, root, d = mount(function()
			return a
		end)
		local function gears(t_: number)
			bar.set({
				phase = "on",
				left = 60,
				total = 11,
				step = "gears",
				players = 4,
				stepT = t_,
				gears = { loaded = { 0, 0, 0 } },
			})
		end
		gears(0) -- beams at 0 and 180 deg; beam 1 reaches 40 deg one second out
		local left, right = d.layer.BeamArcleft, d.layer.BeamArcright
		t.expect(left.Visible and not right.Visible, "the beam sweeps in from the left rim")
		a = 0
		gears(0)
		t.expect(not left.Visible and not right.Visible, "inside the beam already: too late")
		a = 90
		gears(0)
		t.expect(not left.Visible, "no beam reaches 90 deg within a second")
		bar.set({ -- a server-published bearing beats the client's computed one
			phase = "on",
			left = 60,
			total = 11,
			step = "gears",
			players = 4,
			angle = 40,
			stepT = 0,
			gears = { loaded = { 0, 0, 0 } },
		})
		t.expect(left.Visible, "state.angle is used when the server sends it")
		bar.set({ phase = "on", left = 60, total = 11, step = "core", players = 4 })
		t.expect(not left.Visible, "the arcs are a gears-thing")
		a = nil :: any -- no bearing (off the deck): nothing warns
		gears(0)
		t.expect(not left.Visible and not right.Visible, "no bearing, no arc")
		bar.set(nil)
		t.expect(not left.Visible and not right.Visible and not root.Visible, "nil hides all")
	end)
end
