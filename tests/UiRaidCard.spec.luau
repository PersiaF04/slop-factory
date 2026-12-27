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
end
