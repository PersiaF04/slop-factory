-- The Patchwork raid's end card (#1189) under the Lune roblox fake, with motion gated.
local roblox = require("@lune/roblox")
local Hud = require("../templates/simulator/src/shared/RaidHud")
local Theme = require("../templates/simulator/src/shared/Theme")
local hex = roblox.Color3.fromHex

local function mount()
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
	d.hp, d.length, d.shown = 40, 180, function(on)
		log.bound = on
	end
	d.phases = require("../templates/simulator/src/shared/RaidPhases")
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
	t.test("a win: the green ribbon, what was paid, Again focused, gone on its timeout", function()
		local card, root, log = mount()
		t.expect(not card.show({ phase = "on", shields = 2, total = 5 }) and not root.Visible)
		t.expect(card.show({ phase = "on", result = "won", me = { rank = 1, taps = 9 } }))
		local text = texts(root, t)
		local title = text[Hud.TEXT.won]
		t.expect(root.Visible and title and text["+2500 Static"], "the title and the pay")
		t.expect(title.Parent.BackgroundColor3 == hex(Theme.base.buy), "a green ribbon")
		t.expect(log.focus == card.again and card.again.Size.Y.Offset >= 44, "the pad")
		log.timeout()
		t.expect(not root.Visible and log.bound == false, "the timeout closes, unbinds")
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

	t.test("your stars, time, damage and session best; the bars' seat stays hidden", function()
		local card, root = mount()
		local won: any = { phase = "on", left = 78, result = "won", total = 5 }
		won.me = { rank = 2, taps = 50 }
		card.show(won)
		local text = texts(root, t)
		t.expect(text["★★★"] and text["Time 1:42 · Damage 50 · New best!"], "stats")
		won.me = { rank = 2, taps = 20 }
		card.show(won)
		text = texts(root, t)
		t.expect(text["★★☆"] and text["Time 1:42 · Damage 20 · Best 50"], "the best holds")
		t.expect(card.leave.Size.Y.Offset >= 44 and not root:FindFirstChild("Bars", true).Visible)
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
end
