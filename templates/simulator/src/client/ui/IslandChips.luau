--!strict
-- The AFK island's paper-craft chips (#1190, part of #1175): the earnings-rate chip (a breeze
-- medallion and "+60/min" from the server's AfkRate), the session timer chip (a clock medallion
-- and the visit's AfkElapsed), a small Back button in the top-left corner, and the orb-collect
-- pop: paper coins fly from the island into the rate chip, which bumps. Display only: every
-- number is a server attribute and Back only sends the AfkBack intent. Built once, no per-frame
-- work; the pop spends FxPool's coin and label budget and settles at once under reduced motion.
--
--   local chips = IslandChips.mount(env, { gui = gui, fit = Fit.apply, slots = Slots, text = t })
--   chips.set(rate, elapsed)        -- on AfkRate / AfkElapsed changes
--   chips.pop("+60 Breeze")         -- on AfkSync "pop"
local IslandChips = {}

local IconArt = require("./IconArt")
local PaperKit = require("./PaperKit")

IslandChips.COINS = 6 -- paper discs per orb pop, inside FxPool.BUDGET.coins
IslandChips.RISE = 0.12 -- how far the "+N" climbs, in screen height
IslandChips.ISLAND = 0.55 -- the screen height where the player stands and the orb pops

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/ColorSequence/Enum/Font
	theme: any, -- shared/Theme
	icons: any, -- shared/Icons
	clock: (number) -> string, -- shared/AfkChips.timer
	motion: any, -- client/ui/Motion
	fx: any, -- client/ui/FxPool
	phone: boolean,
	abbreviate: (number) -> string,
}

function IslandChips.mount(env: Env, o: any): any
	local r, T, motion = env.rbx, env.theme, env.motion
	local UDim2, K = r.UDim2, T.base
	local Vector2 = r.Vector2 -- the device check reads literal `Vector2.new`
	local k = PaperKit.new({ rbx = r, theme = T, phone = env.phone })
	local ink = T.textOn(K, "paper")
	local art = { rbx = r, motion = motion, theme = T }

	-- A paper pill on an offset kraft shadow, a medallion on its left, a number beside it.
	local function chip(parent: any, name: string, at: any?, icon: any): (any, any, any, any)
		local holder = k.box(parent)
		holder.Name, holder.Size = name, UDim2.fromScale(1, 1)
		if at then
			o.fit(holder, at)
		end
		local shadow = k.box(holder, K.kraft, -1)
		shadow.Name, shadow.Size = "Shadow", UDim2.fromScale(1, 1)
		k.at(shadow, 0, 0, 0, 0, 0.08, 0) -- the cut card's lift
		local face = k.box(holder, K.paper, -1, T.stroke.regular)
		face.Name, face.Size = "Face", UDim2.fromScale(1, 1)
		local medal = IconArt.new(art, icon)
		medal.frame.SizeConstraint = r.Enum.SizeConstraint.RelativeYY -- square, from the height
		medal.frame.Size = UDim2.fromScale(0.84, 0.84)
		k.at(medal.frame, 0, 0.5, 0, 4, 0.5, 0)
		medal.frame.Parent = face
		local label = k.label(face, "number", ink)
		label.Name, label.Size = "Value", UDim2.new(0.7, -6, 1, 0)
		label.TextXAlignment = r.Enum.TextXAlignment.Center
		k.at(label, 1, 0.5, 1, -6, 0.5, 0)
		return holder, face, label, medal
	end

	local icons = env.icons
	local rateChip, rateFace, rate, breeze =
		chip(o.gui, "Rate", o.slots.afkRate, icons.currency("Breeze"))
	local _, _, timer = chip(o.gui, "Timer", o.slots.afkClock, icons.ART.clock)

	-- Back: a pressable chip in the corner; the label reads "Back", the arrow says where.
	local back = r.Instance.new("TextButton")
	back.Name, back.Text, back.BackgroundTransparency, back.AutoButtonColor = "Back", "", 1, false
	o.fit(back, o.slots.afkBack)
	back.Parent = o.gui
	local floor = r.Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = Vector2.new(44, 44), back
	local backArt, _, backLabel = chip(back, "Art", nil, icons.menu("back"))
	backLabel.Text = o.text.back
	motion.press(back, backArt)

	-- Mid-island, where the player stands and the orb pops: the discs' launch point.
	local island = k.box(o.gui)
	island.Name, island.Size = "Island", UDim2.fromScale(0, 0)
	k.at(island, 0.5, 0.5, 0.5, 0, IslandChips.ISLAND, 0)

	local chips = { back = back, rate = rateChip }
	function chips.set(perMinute: number, elapsed: number)
		rate.Text = string.format(o.text.rate, env.abbreviate(perMinute))
		rateFace.BackgroundColor3 =
			k.hex(if perMinute > 0 then K.paper else T.mix(K.paper, K.kraft, 0.4))
		timer.Text = env.clock(elapsed)
	end

	-- The orb pop: discs burst from mid-island into the rate chip; a "+N" rises and fades.
	function chips.pop(text: string)
		env.fx.coins(env.fx.centre(island), env.fx.centre(rateChip), {
			count = IslandChips.COINS,
			disc = K.premium,
			done = breeze.bump,
		})
		local l = motion.enabled() and env.fx.lease("label")
		if not l then
			return
		end
		l.BackgroundTransparency, l.Text, l.TextTransparency = 1, text, 0
		l.TextScaled, l.ZIndex = false, 10 -- a pooled label may come back from another lane
		l.FontFace, l.TextSize = T.font("number", r.Font, r.Enum), T.size("number", env.phone)
		l.TextColor3, l.TextStrokeColor3, l.TextStrokeTransparency =
			k.hex(K.premium), k.hex(K.ink), 0
		l.AnchorPoint, l.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.1)
		l.Position = UDim2.fromScale(0.5, IslandChips.ISLAND) -- device-check: ignore (a rising FX number)
		l.Parent = o.gui
		local tween = motion.tween(l, "rise", {
			Position = UDim2.fromScale(0.5, IslandChips.ISLAND - IslandChips.RISE), -- device-check: ignore (FX)
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		})
		if tween then
			tween.Completed:Once(function()
				env.fx.release(l)
			end)
		else
			env.fx.release(l)
		end
	end
	return chips
end

return table.freeze(IslandChips)
