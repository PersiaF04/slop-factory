-- The Patchwork raid's end card (#1189) under the Lune roblox fake, with motion gated.
local roblox = require("@lune/roblox")
local Hud = require("../templates/simulator/src/shared/RaidHud")
local Theme = require("../templates/simulator/src/shared/Theme")
local hex = roblox.Color3.fromHex

local function mount(stacked: boolean?)
	local motion = require("../templates/simulator/src/client/ui/Motion").new({
		TweenInfo = { new = function() end },
		Enum = roblox.Enum,
		Instance = roblox.Instance,
		Spring = require("../packages/framework/src/Spring"),
		reducedMotion = function()
			return true
		end,
	} :: any)
	local log: any = {}
	local gated = setmetatable({ press = function() end }, { __index = motion }) -- no GuiState in Lune
	local d: any = { rbx = roblox, Theme = Theme, tokens = Theme.base, Hud = Hud, motion = gated }
	d.Fit, d.slot, d.layer, d.phone =
		{ apply = function() end }, {}, roblox.Instance.new("Frame"), true
	d.fx, d.win, d.fmt = {}, 2500, tostring -- gated: no confetti, so no FxPool lease
	d.phases = require("../templates/simulator/src/shared/RaidPhases")
	d.hp, d.stacked = 40, stacked -- taps per shield
	d.icon = function(parent: any, phase: string) -- a named stub for the phase medallion
		local icon = roblox.Instance.new("Frame")
		icon.Name = `Icon{phase}`
		icon.Parent = parent
		return icon
	end
	d.delay = function(_, fn)
		log.timeout = fn
	end
	d.focus = function(b)
		log.focus = b
	end
	return require("../templates/simulator/src/client/ui/RaidCard").mount(d), d.layer.RaidCard, log
end

local function texts(root: any, t: any): { [string]: any }
	local out = {}
	for _, g in root:GetDescendants() do
		if g:IsA("TextLabel") or g:IsA("TextButton") then
			out[g.Text] = g
			t.expect(g.TextSize >= 14 and not g.TextScaled, g.Text)
		end
	end
	return out
end

return function(t)
	t.test("a win: the green ribbon, what was paid, OK focused, gone on its timeout", function()
		local card, root, log = mount()
		t.expect(not card.show({ phase = "on", shields = 2, total = 5 }) and not root.Visible)
		t.expect(card.show({ phase = "on", result = "won", me = { rank = 1, taps = 9 } }))
		local text = texts(root, t)
		local title = text[Hud.TEXT.won]
		t.expect(root.Visible and title and text["+2500 Static"], "the title and the pay")
		t.expect(title.Parent.BackgroundColor3 == hex(Theme.base.buy), "a green ribbon")
		t.expect(log.focus == card.ok and card.ok.Size.Y.Offset >= 44, "a pad lands on OK")
		log.timeout()
		t.expect(not root.Visible, "the timeout closes it")
	end)

	t.test("a loss: the red ribbon, the shields left; an old timeout spares a new card", function()
		local card, root, log = mount()
		local lost = { result = "lost", shields = 3, me = { rank = 2, taps = 4 } }
		card.show(lost)
		local first = log.timeout
		card.hide()
		card.show(lost)
		first()
		t.expect(root.Visible, "the first card's timeout leaves the second up")
		local text = texts(root, t)
		t.expect(text[Hud.TEXT.lost].Parent.BackgroundColor3 == hex(Theme.base.close), "red")
		t.expect(text[string.format(Hud.TEXT.lostBody, 3)], "the shields left")
	end)

	t.test("an MVP row per phase, your own washed gold; practice raids say Practice", function()
		local card, root = mount()
		t.expect(card.show({
			phase = "on",
			result = "won",
			me = { rank = 1, taps = 9 },
			mvps = {
				shields = { name = "Ann", stat = 212 },
				gears = { name = "Bo", stat = 9 },
				core = { name = "Cy", stat = 640, me = true },
			},
		}))
		local text = texts(root, t)
		t.expect(text.Ann and text["212 taps"], "the shields MVP in taps")
		t.expect(text.Bo and text["9 cores"], "the gears MVP in cores")
		t.expect(text.Cy and text["640 damage"], "the core MVP in damage")
		t.expect(
			text["212 taps"].TextSize == Theme.size("number", true)
				and not text["212 taps"].TextWrapped,
			"the stat rides the number role on one line"
		)
		local wash = function(row: any)
			for _, g in row:GetChildren() do
				if g:IsA("Frame") and g.BackgroundColor3 == hex(Theme.base.premium) then
					return g
				end
			end
			return nil
		end
		local mine, theirs = text.Cy.Parent, text.Ann.Parent
		t.expect(
			math.abs(wash(mine).BackgroundTransparency - 0.72) < 0.01
				and wash(theirs).BackgroundTransparency == 1,
			"only your own row wears the gold wash"
		)
		t.expect(mine.Medallion:FindFirstChild("Iconcore"), "the phase medallion seats the icon")
		t.expect(not text.Practice.Parent.Visible, "no practice chip on a real raid")
		t.expect(card.show({
			phase = "on",
			result = "won",
			me = { rank = 1, taps = 9 },
			practice = true,
			mvps = {},
		}))
		text = texts(root, t)
		t.expect(text.Practice.Parent.Visible, "a practice raid says Practice")
		t.expect(text["+625 Static"], "the practice payout at PRACTICE.reward of the win")
	end)

	t.test("party bars: each raider's share of the raid, yours premium (#2030)", function()
		local card, root = mount()
		local raid = {
			result = "won",
			total = 3,
			party = { { name = "Ann", taps = 90 }, { name = "Bo", taps = 30 } },
			me = { rank = 2, taps = 30 },
		}
		t.expect(card.show(raid))
		local bars = root:FindFirstChild("Bars", true) :: any
		local function bar(i: number): any
			return bars:FindFirstChild(`Bar{i}`)
		end
		texts(root, t) -- text at least 14 at the phone size (800x360)
		t.expect(bars.Visible and bar(1).Visible and bar(2).Visible and not bar(3).Visible)
		t.expect(bar(1).Raider.Text == "Ann" and bar(2).Raider.Text == Hud.TEXT.you, "you, by name")
		t.expect(bar(1).Share.Text == "75%" and bar(2).Share.Text == "25%", bar(1).Share.Text)
		local ann, mine = bar(1).Track.Fill, bar(2).Track.Fill
		t.expect(ann.Size.X.Scale == 0.75 and mine.Size.X.Scale == 0.25, "widths are the shares")
		t.expect(
			mine.BackgroundColor3 == hex(Theme.base.premium)
				and ann.BackgroundColor3 == hex(Theme.base.sky),
			"your bar is premium, the others sky"
		)
		t.expect(math.abs(bars.Size.X.Scale - 0.92) < 1e-3, "no MVPs: the bars take the whole band")
		raid.mvps = { shields = { name = "Ann", stat = 90 } }
		card.show(raid)
		local mvp = texts(root, t)["90 taps"].Parent
		t.expect(
			bars.Position.X.Scale < 0.5 and mvp.Position.X.Scale > 0.5,
			"landscape: side by side"
		)
		card, root = mount(true)
		card.show(raid)
		bars, mvp = root:FindFirstChild("Bars", true), texts(root, t)["90 taps"].Parent
		t.expect(
			math.abs(bars.Size.X.Scale - 0.92) < 1e-3
				and mvp.Position.Y.Scale > bars.Position.Y.Scale,
			"portrait: stacked, bars over the MVPs"
		)
		raid.party, raid.me = nil, nil
		card.show(raid)
		t.expect(not bars.Visible, "no party, no bars")
	end)

	t.test("the four bars end above OK on every screen (#2164 review)", function()
		local Fit = require("../packages/framework/src/device/Fit")
		local Layout = require("../packages/framework/src/device/Layout")
		local Slots = require("../templates/simulator/src/shared/Slots")
		local RaidCard = require("../templates/simulator/src/client/ui/RaidCard")
		local B, ok = RaidCard.BAND, RaidCard.OK
		for name, s in Fit.SCREENS do
			local h = Fit.rect(
				Slots.raidCard,
				Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
			).height
			local bottom, okTop = (B.y + B.h / 2) * h, ok.y * h - ok.px / 2
			t.expect(bottom + 2 <= okTop, `{name}: the band ends {bottom} px, OK starts {okTop} px`)
			t.expect(B.h * h / 4 >= 16, `{name}: a bar row is {B.h * h / 4} px`)
		end
	end)
end
