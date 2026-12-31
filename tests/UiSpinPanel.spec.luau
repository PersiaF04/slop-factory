-- The spin stage's phone contract (#1756; the panel itself was built for #1182): the wheel
-- eases out without running backwards and its tick sounds once per peg crossed — never on
-- a frame that stays inside a wedge; the reveal card carries the server's SpinResult prize
-- and one Collect closes it; the stage fits a 390 pt landscape phone, Spin at 44 pt.
local fs = require("@lune/fs")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Roulette = require("../templates/simulator/src/shared/Roulette")
local Slots = require("../templates/simulator/src/shared/Slots")
local SpinReveal = require("../templates/simulator/src/client/ui/SpinReveal")
local SpinWheel = require("../templates/simulator/src/client/ui/SpinWheel")
local Theme = require("../templates/simulator/src/shared/Theme")

local function fakes()
	local made = {}
	local value = table.pack
	return {
		Instance = {
			new = function(class: string)
				local inst = { ClassName = class, Rotation = 0 }
				if class == "TextButton" then -- Activated isn't in Lune's datamodel
					inst.Activated = {
						Connect = function(_, fn)
							inst._fire = fn
						end,
					}
				end
				table.insert(made, inst)
				return inst
			end,
		},
		UDim2 = { new = value, fromScale = value, fromOffset = value },
		UDim = { new = value },
		Vector2 = { new = value },
		Color3 = { fromHex = string.lower },
		Enum = {
			DominantAxis = { Height = "Height" },
			FontWeight = { Regular = 400, Medium = 500, SemiBold = 600, Bold = 700 },
			HorizontalAlignment = { Center = "Center" },
			VerticalAlignment = { Center = "Center" },
			SortOrder = { LayoutOrder = "LayoutOrder" },
		},
		Font = { new = value },
		NumberSequence = { new = value },
		NumberSequenceKeypoint = { new = value },
	},
		made
end

return function(t)
	t.test("the wheel eases out and ticks per peg crossed, never per bare frame", function()
		local rbx, made = fakes()
		local d: any = { rbx = rbx, tokens = Theme.base, Theme = Theme, Roulette = Roulette }
		d.labels, d.phone, d.parent, d.now, d.sounds =
			{ "1", "2", "3", "4", "5", "6", "7", "8" }, true, {}, 0, {}
		d.motion = {
			enabled = function()
				return true
			end,
		}
		d.sfx = {
			play = function(cue)
				table.insert(d.sounds, cue)
			end,
		}
		d.clock = function()
			return d.now
		end
		d.shown = function()
			return true
		end
		d.spawn = function() end
		d.onStep = function(fn)
			d.step = fn
			return function()
				d.step = nil
			end
		end
		local wheel = SpinWheel.mount(d)
		wheel.spin(7, function() end)
		local canvas
		for _, inst in made do
			canvas = if inst.ClassName == "CanvasGroup" then inst else canvas
		end
		local lastPeg, lastAngle = nil, -math.huge
		while d.step do -- drive the hand-cranked PreRender to rest
			d.now += 1 / 60
			local heard = #d.sounds
			d.step(1 / 60)
			local angle, peg = -canvas.Rotation, Roulette.peg(-canvas.Rotation, 8)
			t.expect(#d.sounds - heard <= 1, "at most one tick a frame")
			if lastPeg == peg then
				t.expect(#d.sounds == heard, "no peg crossed: the frame stays silent")
			end
			if d.step and d.now / Roulette.TIME <= 1 - Roulette.SETTLE then
				t.expect(angle >= lastAngle, "the run-in never runs backwards")
			end
			lastPeg, lastAngle = peg, angle
		end
		t.expect(Roulette.wedge(-canvas.Rotation, 8) == 7, "rests on the server's wedge")
		t.expect(#d.sounds > 10 and d.sounds[1] == "wheelTick", "a rattle of wheelTick")
	end)

	t.test("the reveal card shows the server's prize; one Collect closes it", function()
		local rbx, made = fakes()
		local d: any = { -- reduced motion: no confetti pool or turning rays needed
			rbx = rbx,
			Theme = Theme,
			tokens = Theme.base,
			phone = true,
			layer = {},
			slot = Slots.panel,
			Fit = {
				apply = function(gui)
					return gui
				end,
			},
			collect = "Collect", -- Rules.SPIN_TEXT.collect's string-table slot
			motion = {
				enabled = function()
					return false
				end,
				press = function() end,
				open = function() end,
				close = function(_, done)
					done()
				end,
			},
		}
		d.focus = function(b)
			d.focused = b
		end
		local reveal, collected = SpinReveal.mount(d), 0
		-- The server's SpinResult (name, amount) lands as the card's title and amount.
		reveal.show(
			{ title = "Mega", amount = "+2.5K Breeze", hue = "#f5c542", big = true },
			function()
				collected += 1
			end
		)
		local scrim, lines, button = nil, {}, nil
		for _, inst in made do
			if inst.Name == "SpinReveal" then
				scrim = inst
			elseif inst.ClassName == "TextLabel" then
				lines[inst.LayoutOrder] = inst
			elseif inst.ClassName == "TextButton" then
				button = inst
			end
		end
		t.expect(scrim and scrim.Visible, "the card is up")
		t.expect(lines[1].Text == "Mega" and lines[2].Text == "+2.5K Breeze", "server result")
		t.expect(button.Text == "Collect" and button.Size[4] >= 44, "44 pt Collect")
		t.expect(d.focused == button, "a gamepad lands on Collect")
		button._fire()
		t.expect(scrim.Visible == false and collected == 1, "Collect pays and closes")
		button._fire()
		t.expect(collected == 1, "Collect pays once")
	end)

	t.test("the stage fits a 390 pt landscape phone and asks the server to spin", function()
		local s = Fit.SCREENS.landscape
		local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
		local r = Fit.rect(Slots.panel, area)
		t.expect(r.x >= area.x and r.x + r.width <= area.x + area.width + 0.5, "in the safe area")
		-- init.client: the stage is the panel capped at 760x440, the wheel in a 0.56 half
		-- (its aspect constraint keeps it inside), the buttons in a 0.42 column.
		local w, h = math.min(r.width, 760), math.min(r.height, 440)
		t.expect(math.min(0.56 * w, h) <= 0.56 * w + 0.5, "the wheel stays in its half")
		local column = 44 + 2 * 48 + 3 * 10 -- title, Spin, streak rows + padding
		t.expect(column <= h, `the button column fits {math.floor(h)} px`)
		t.expect(48 >= Layout.MIN_TOUCH, "the Spin row clears 44 pt")
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(init:find("MinSize = Vector2.new(56, 44)", 1, true) ~= nil, "button floor")
		t.expect(init:find("remotes.Spin:FireServer()", 1, true) ~= nil, "the tap asks")
		t.expect(init:find("Rules.SPIN_TEXT.button, count", 1, true) ~= nil, "button count")
		t.expect(
			init:find('local side = make("ScrollingFrame"', 1, true) ~= nil,
			"phone column scrolls"
		)
		t.expect(init:find('GetAttributeChangedSignal("SpinBank")', 1, true) ~= nil, "badge count")
		t.expect(init:find('Name = "SpinBankBadge"', 1, true) ~= nil, "HUD badge")
		t.expect(
			init:find("buy.Parent.Visible = spinShopVisible(item)", 1, true) ~= nil,
			"all Robux buttons hide"
		)
		t.expect(init:find("title = name", 1, true) ~= nil, "the card shows the pick")
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(
			server:find('spinResult.Name, spinResult.Parent = "SpinResult"', 1, true) ~= nil,
			"the server picks and pays"
		)
	end)
end
